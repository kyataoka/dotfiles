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

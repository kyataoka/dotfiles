#!/bin/zsh
# Behaviour tests for scripts/lib/permissions.sh: the check for Full Disk Access.
#
# The real check opens files that macOS protects. Here it is pointed at ordinary files and at
# paths that do not exist, so the tests read two files of this repository and write nothing.
# Whether macOS really refuses the protected files cannot be tested from a script.
#
# Usage: zsh tests/permissions_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
readonly READABLE="$ROOT/README.md" ALSO_READABLE="$ROOT/config.ini.example"
readonly MISSING="$ROOT/no-such-folder/no-such-file" ALSO_MISSING="/nonexistent/protected.db"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

source "$ROOT/scripts/lib/permissions.sh" 2>/dev/null

# verdict <probe file...>: "granted" or "denied", plus anything the check printed.
verdict() {
  ( if has_full_disk_access "$@"; then print granted; else print denied; fi ) 2>&1
}

print -r -- "[has_full_disk_access: 保護されたファイルを開けるかで判定する]"
if (( ! $+functions[has_full_disk_access] )); then
  ng "scripts/lib/permissions.sh から has_full_disk_access を読み込める"
else
  ok "scripts/lib/permissions.sh から has_full_disk_access を読み込める"

  expect "開けるファイルがあれば、権限ありと判定する" "granted" "$(verdict "$READABLE")"
  expect "どれも開けなければ、権限なしと判定する" "denied" "$(verdict "$MISSING" "$ALSO_MISSING")"
  expect "1 つ目が無くても、2 つ目を開ければ権限ありと判定する" "granted" "$(verdict "$MISSING" "$READABLE")"
  expect "1 つ目を開ければ、2 つ目が無くても権限ありと判定する" "granted" "$(verdict "$ALSO_READABLE" "$MISSING")"
  expect "開けないときにエラーの文を画面に出さない" "denied" "$(verdict "$MISSING")"
  expect "判定に使うファイルを指定しなければ、既定の 2 つで判定する（結果はこの端末の権限しだい）" "1" \
    "$([[ "$(verdict)" == (granted|denied) ]] && print 1)"
  expect "既定のファイルに、どの Mac にもある権限データベースが入っている" "1" \
    "$(print -r -- "${(j:|:)FULL_DISK_ACCESS_PROBES}" | grep -c 'com.apple.TCC/TCC.db')"
fi

print -r -- $'\n'"[open_full_disk_access_settings: 設定のページを開く]"
if (( ! $+functions[open_full_disk_access_settings] )); then
  ng "scripts/lib/permissions.sh から open_full_disk_access_settings を読み込める"
else
  readonly PANE="x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
  # opened <macOS version>: open, sleep and sw_vers are stand-ins, so System Settings is not opened
  opened() {
    ( open() { print -r -- "open $*" }; sleep() { print -r -- sleep }; sw_vers() { print -r -- "$macos" }
      macos="$1"; open_full_disk_access_settings )
  }
  for version in 26.4 27.2.1; do
    expect "macOS $version: 設定アプリを開いて待ってから、フルディスクアクセスのページを開く" \
      "$(print -rl -- "open $PANE" "sleep" "open $PANE?Privacy_AllFiles")" "$(opened $version)"
  done
  for version in 27.3 27.3.1 27.10 28.0; do
    expect "macOS $version: フルディスクアクセスを含む「システムとアプリの保護の上書き」を開く" \
      "$(print -rl -- "open $PANE" "sleep" "open $PANE?Privacy_Accessibility")" "$(opened $version)"
  done
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

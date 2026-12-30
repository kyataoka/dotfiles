#!/bin/zsh
# Behaviour tests for scripts/lib/xcode_formulae.sh: formulae that need Xcode wait until it is there.
#
# brew and xcode-select are stand-ins that only print, and the hand-off file is in a temporary
# folder that is removed at the end, so nothing is installed.
#
# Usage: zsh tests/xcode_formulae_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
readonly WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

typeset -gA _MSG
_MSG[xcode_formulae_deferred]="MSG deferred %s"
_MSG[xcode_formulae_waiting]="MSG waiting %s"
_MSG[brew_bundle_failed]="MSG failed"
_MSG[continue_prompt]="continue? "
source "$ROOT/scripts/lib/xcode_formulae.sh" 2>/dev/null
BREW_AFTER_XCODE_FILE="$WORK/after_xcode"
BREWFILE="$WORK/Brewfile"
print -rl -- 'tap "meta/fb", "https://example.invalid"' 'brew "tree"' '# Linter' 'brew "swiftlint"' 'brew "meta/fb/idb-companion", trusted: true' > "$BREWFILE"

readonly CLT=/Library/Developer/CommandLineTools XCODE=/Applications/Xcode-27.3.0.app/Contents/Developer
xcode-select() { print -r -- "$SELECTED" }
confirm() { print -r -- "ASK $1"; [[ "$ANSWER" == y ]] }
brew() { print -r -- "RUN brew $*"; sed 's/^/  < /'; return ${BREW_FAILS:-0} }
kept() { cat "$BREW_AFTER_XCODE_FILE" 2>/dev/null || print -r -- none }

if (( ! $+functions[defer_xcode_formulae] || ! $+functions[install_xcode_formulae] )); then
  ng "scripts/lib/xcode_formulae.sh から関数を読み込める"
else
  print -r -- "[defer_xcode_formulae: Xcode が無い間は飛ばして書き留める]"
  # skipped <existing skip list>: the messages and the skip list afterwards
  skipped() { ( HOMEBREW_BUNDLE_BREW_SKIP="$1"; defer_xcode_formulae; print -r -- "skip=$HOMEBREW_BUNDLE_BREW_SKIP" ) }
  SELECTED=$CLT
  expect "2 つとも飛ばす指定に加わる" $'MSG deferred swiftlint meta/fb/idb-companion\nskip=tree swiftlint meta/fb/idb-companion' "$(skipped tree)"
  expect "飛ばした名前を書き留める" $'swiftlint\nmeta/fb/idb-companion' "$(kept)"
  expect "選択画面で外されたものは、あとから入れない" $'MSG deferred meta/fb/idb-companion\nskip=swiftlint meta/fb/idb-companion' "$(skipped swiftlint)"
  expect "書き留めるのも外されていないものだけ" "meta/fb/idb-companion" "$(kept)"
  expect "両方外されていれば何もしない" "skip=swiftlint meta/fb/idb-companion" "$(skipped "swiftlint meta/fb/idb-companion")"
  expect "前回の書き留めは残らない" none "$(kept)"
  SELECTED=$XCODE
  expect "Xcode があれば飛ばさない" "skip=tree" "$(skipped tree)"

  print -r -- $'\n'"[install_xcode_formulae: Xcode が入ったあとに入れる]"
  readonly RUN=$'RUN brew bundle --verbose --file=-\n  < brew "swiftlint"\n  < brew "meta/fb/idb-companion", trusted: true'
  save() { print -rl -- swiftlint meta/fb/idb-companion > "$BREW_AFTER_XCODE_FILE" }
  result() { ( set -e; install_xcode_formulae ); print -r -- "status=$?" }
  rm -f -- "$BREW_AFTER_XCODE_FILE"
  expect "書き留めが無ければ何もしない" "status=0" "$(result)"
  save; SELECTED=$CLT
  expect "Xcode がまだ無ければ知らせるだけ" $'MSG waiting swiftlint meta/fb/idb-companion\nstatus=0' "$(result)"
  expect "その場合は書き留めを残す（あとで xcode.sh だけ実行できる）" $'swiftlint\nmeta/fb/idb-companion' "$(kept)"
  SELECTED=$XCODE
  expect "Brewfile の行をオプションごと brew bundle に渡す" "$RUN"$'\nstatus=0' "$(result)"
  expect "入ったら書き留めを消す" none "$(kept)"
  save; BREW_FAILS=1; ANSWER=y
  expect "失敗したら続行を尋ねる" "$RUN"$'\nMSG failed\nASK continue? \nstatus=0' "$(result)"
  expect "失敗したら書き留めを残す" $'swiftlint\nmeta/fb/idb-companion' "$(kept)"
  ANSWER=n
  expect "続行を断ると失敗として終わる" "$RUN"$'\nMSG failed\nASK continue? \nstatus=1' "$(result)"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

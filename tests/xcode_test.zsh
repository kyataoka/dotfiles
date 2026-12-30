#!/bin/zsh
# Behaviour tests for scripts/lib/xcode.sh: when Xcode is installed with xcodes, when the
# step is skipped, and what happens after a failure.
#
# xcodes, sudo and the other commands are stand-ins that only print what they were asked
# to do, and PATH points nowhere while they run, so nothing is downloaded or installed.
#
# Usage: zsh tests/xcode_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

typeset -gA _MSG
_MSG[xcodes_missing]="MSG xcodes missing"
_MSG[xcode_already_installed]="MSG already installed"
_MSG[xcode_signin_notice]="MSG sign in"
_MSG[xcode_install_failed]="MSG failed"
_MSG[continue_prompt]="continue? "
_MSG[xcode_retry_prompt]="retry? "
source "$ROOT/scripts/lib/xcode.sh" 2>/dev/null

# lines <line...>: the given lines joined the way the output is compared.
lines() { print -rl -- "$@" }

# outcome: what install_xcode prints and returns in the situation described by these variables,
# called the way scripts/xcode.sh calls it (under set -e).
#   OPTION        value of [options] xcode in config.ini
#   HAVE_XCODES   1 when the xcodes command exists
#   INSTALLED     what `xcodes installed` prints
#   INSTALL_FAILS how many times `xcodes install` fails before it succeeds
#   RETRY         the answer to "retry?"
#   SUDO_FAILS    1 when the commands run with sudo fail
#   ANSWER        the answer to "continue?"
outcome() {
  (
    PATH=/nonexistent
    integer failures_left=${INSTALL_FAILS:-0}
    read_config() { [[ "$1.$2" == options.xcode ]] && print -r -- "$OPTION"; return 0 }
    xcodes() {
      if [[ "$1" == installed ]]; then
        [[ -n "$INSTALLED" ]] && print -r -- "$INSTALLED"
        return 0
      fi
      print -r -- "RUN xcodes $*"
      if [[ "$1" == install ]] && (( failures_left > 0 )); then (( failures_left -= 1 )); return 1; fi
      return 0
    }
    sudo() { print -r -- "RUN sudo $*"; [[ "$SUDO_FAILS" == 1 ]] && return 1; return 0 }
    confirm() { print -r -- "ASK $1"; if [[ "$1" == "retry? " ]]; then [[ "$RETRY" == y ]]; else [[ "$ANSWER" == y ]]; fi }
    [[ "$HAVE_XCODES" == 1 ]] || unfunction xcodes
    ( set -e; install_xcode )
    print -r -- "status=$?"
  ) 2>&1
}

readonly LISTED=$'27.2 (27B48) [Apple Silicon] (Selected)\t/Applications/Xcode.app'
readonly INSTALL="RUN xcodes install --latest --select"
readonly LICENSE="RUN sudo xcodebuild -license accept"
readonly FIRST_LAUNCH="RUN sudo xcodebuild -runFirstLaunch"

print -r -- "[install_xcode: 対象外のとき]"
if (( ! $+functions[install_xcode] )); then
  ng "scripts/lib/xcode.sh から install_xcode を読み込める"
else
  ok "scripts/lib/xcode.sh から install_xcode を読み込める"

  expect "希望していなければ何もしない" "status=0" "$(OPTION=off HAVE_XCODES=1 outcome)"
  expect "config.ini に項目が無くても何もしない" "status=0" "$(OPTION= HAVE_XCODES=1 outcome)"
  expect "xcodes が無ければ案内を出して飛ばす" "$(lines 'MSG xcodes missing' status=0)" "$(OPTION=on HAVE_XCODES=0 outcome)"

  print -r -- $'\n'"[install_xcode: 入れるとき]"
  expect "Xcode が無ければ最新版を入れて選択し、ライセンスと初期設定を済ませる" \
    "$(lines 'MSG sign in' $INSTALL $LICENSE $FIRST_LAUNCH status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALLED= outcome)"
  expect "Xcode が既にあれば入れ直さず、ライセンスと初期設定だけ行う" \
    "$(lines 'MSG already installed' $LICENSE $FIRST_LAUNCH status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALLED=$LISTED outcome)"
  expect "版の一覧でない出力は「無い」として扱う" \
    "$(lines 'MSG sign in' $INSTALL $LICENSE $FIRST_LAUNCH status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALLED='No Xcode versions are installed' outcome)"

  print -r -- $'\n'"[install_xcode: 失敗したとき]"
  expect "導入に失敗したらやり直すかを尋ね、はい ならもう一度入れる" \
    "$(lines 'MSG sign in' $INSTALL 'MSG failed' 'ASK retry? ' $INSTALL $LICENSE $FIRST_LAUNCH status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALL_FAILS=1 RETRY=y outcome)"
  expect "何度でもやり直せる" \
    "$(lines 'MSG sign in' $INSTALL 'MSG failed' 'ASK retry? ' $INSTALL 'MSG failed' 'ASK retry? ' $INSTALL $LICENSE $FIRST_LAUNCH status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALL_FAILS=2 RETRY=y outcome)"
  expect "やり直しを断ると続行を尋ね、はい なら成功として終わる" \
    "$(lines 'MSG sign in' $INSTALL 'MSG failed' 'ASK retry? ' 'ASK continue? ' status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALL_FAILS=1 RETRY=n ANSWER=y outcome)"
  expect "やり直しも続行も断ると、失敗として終わる" \
    "$(lines 'MSG sign in' $INSTALL 'MSG failed' 'ASK retry? ' 'ASK continue? ' status=1)" "$(OPTION=on HAVE_XCODES=1 INSTALL_FAILS=1 RETRY=n ANSWER=n outcome)"
  expect "初期設定に失敗したら、そこで止めて続行を尋ねる" \
    "$(lines 'MSG already installed' $LICENSE 'MSG failed' 'ASK continue? ' status=0)" "$(OPTION=on HAVE_XCODES=1 INSTALLED=$LISTED SUDO_FAILS=1 ANSWER=y outcome)"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

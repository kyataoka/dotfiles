#!/bin/zsh
# Behaviour tests for scripts/lib/brew_skip.sh: how the package selection made in
# config.sh reaches brew.sh as the skip lists of `brew bundle`.
#
# Everything goes through variables and pipes, so the tests write nothing and run
# neither Homebrew nor any of the setup scripts.
#
# Usage: zsh tests/brew_skip_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

source "$ROOT/scripts/lib/brew_skip.sh" 2>/dev/null

# The arrays config.sh fills in before it asks for the skip lists.
typeset -a brew_items cask_items mas_items selected_brew selected_cask selected_mas
typeset -A mas_ids
brew_items=(cbonsai artemnovichkov/tap/hinge mise)
cask_items=(alfred sill google-chrome)
mas_items=("1Password for Safari" Keynote "Apple Configurator")
mas_ids=("1Password for Safari" 1569813296 Keynote 409183694 "Apple Configurator" 1037126344)

# lines <line...>: the given lines joined the way brew_skip_lines prints them.
lines() { print -rl -- "$@" }

# exported <skip lines>: the three variables after brew_skip_export has read the lines.
exported() {
  (
    unset HOMEBREW_BUNDLE_BREW_SKIP HOMEBREW_BUNDLE_CASK_SKIP HOMEBREW_BUNDLE_MAS_SKIP
    [[ -n "$2" ]] && export HOMEBREW_BUNDLE_BREW_SKIP="$2"
    print -r -- "$1" | brew_skip_export
    print -r -- "brew=[${HOMEBREW_BUNDLE_BREW_SKIP-unset}] cask=[${HOMEBREW_BUNDLE_CASK_SKIP-unset}] mas=[${HOMEBREW_BUNDLE_MAS_SKIP-unset}]"
  )
}

print -r -- "[brew_skip_lines: 外された項目を 3 行にする]"
if (( ! $+functions[brew_skip_lines] || ! $+functions[brew_skip_export] )); then
  ng "scripts/lib/brew_skip.sh から関数を読み込める"
else
  ok "scripts/lib/brew_skip.sh から関数を読み込める"

  selected_brew=($brew_items); selected_cask=($cask_items); selected_mas=("${mas_items[@]}")
  expect "全部選ぶと、どの行も空" "$(lines 'brew ' 'cask ' 'mas ')" "$(brew_skip_lines)"

  selected_brew=(artemnovichkov/tap/hinge mise); selected_cask=(alfred google-chrome); selected_mas=(Keynote "Apple Configurator")
  expect "1 件ずつ外すと、その 1 件だけが載る" "$(lines 'brew cbonsai' 'cask sill' 'mas 1569813296')" "$(brew_skip_lines)"

  selected_brew=(cbonsai); selected_cask=(sill); selected_mas=(Keynote)
  expect "複数外すと、空白区切りで並ぶ（App Store は ID）" \
    "$(lines 'brew artemnovichkov/tap/hinge mise' 'cask alfred google-chrome' 'mas 1569813296 1037126344')" "$(brew_skip_lines)"

  selected_brew=(); selected_cask=(); selected_mas=()
  expect "全部外すと、全項目が載る" \
    "$(lines 'brew cbonsai artemnovichkov/tap/hinge mise' 'cask alfred sill google-chrome' 'mas 1569813296 409183694 1037126344')" "$(brew_skip_lines)"

  print -r -- $'\n'"[brew_skip_export: 3 行を brew bundle の変数にする]"
  expect "各行が対応する変数に入る" "brew=[cbonsai mise] cask=[sill] mas=[1569813296 409183694]" \
    "$(exported "$(lines 'brew cbonsai mise' 'cask sill' 'mas 1569813296 409183694')")"
  expect "空の行は空の変数になる（何も飛ばさない）" "brew=[] cask=[] mas=[]" "$(exported "$(lines 'brew ' 'cask ' 'mas ')")"
  expect "知らない種類の行は無視する" "brew=[cbonsai] cask=[unset] mas=[unset]" "$(exported "$(lines 'tap x/y' 'brew cbonsai')")"
  expect "元から設定されていた値は上書きする" "brew=[] cask=[] mas=[]" "$(exported "$(lines 'brew ' 'cask ' 'mas ')" "left-over")"

  print -r -- $'\n'"[config.sh から brew.sh まで通して]"
  selected_brew=(cbonsai mise); selected_cask=(alfred sill google-chrome); selected_mas=("1Password for Safari" Keynote)
  expect "外した項目が、そのまま変数に届く" "brew=[artemnovichkov/tap/hinge] cask=[] mas=[1037126344]" "$(exported "$(brew_skip_lines)")"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

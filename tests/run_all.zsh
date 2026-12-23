#!/bin/zsh
# Runs every test in this folder and prints one line per test.
#
# The .zsh tests only read files. The .py tests run a copy of one script in a temporary
# folder (see their headers); together they take a few minutes.
#
# Usage: zsh tests/run_all.zsh [repository root]

emulate -L zsh
setopt null_glob

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i failed=0

# run <command...>: the last argument but one is the test file; its last output line is the summary.
run() {
  local label="${${@[-2]}#$ROOT/}" out
  out=$("$@" 2>&1)
  if (( $? == 0 )); then
    print -r -- "  ok   $label — ${${(f)out}[-1]}"
  else
    failed+=1
    print -r -- "  FAIL $label — ${${(f)out}[-1]}"
    print -r -- "$out" | grep -E '^  FAIL|^         |Traceback|Error' | head -12 | sed 's/^/       /'
  fi
}

for test_file in "$ROOT"/tests/*.zsh; do
  [[ "${test_file:t}" == run_all.zsh ]] || run zsh "$test_file" "$ROOT"
done
for test_file in "$ROOT"/tests/*.py; do
  run python3 "$test_file" "$ROOT"
done

print -r -- $'\n'"失敗したテスト: $failed 本"
(( failed == 0 ))

#!/bin/zsh
# Consistency checks for this repository.
#
# Only reads files under the repository root: it writes nothing, runs none of the
# setup scripts and needs no git, brew, mise or network, so it is safe to run on a
# set-up Mac. It cannot tell whether the setup actually works on a fresh Mac.
#
# Usage: zsh tests/check.zsh [repository root]

emulate -L zsh
setopt null_glob

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

section() { print -r -- $'\n'"[$1]" }
ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect_none <label> [offending item...]: passes when no offending item is given.
expect_none() {
  local label="$1"; shift
  if (( $# == 0 )); then ok "$label"; else ng "$label" "${(j:, :)@}"; fi
}

# expect_some <label> <count>: a list every later check iterates over must not be
# empty, otherwise those checks would pass without having looked at anything.
expect_some() {
  if (( $2 > 0 )); then ok "$1（$2 件）"; else ng "$1" "1 件も読み取れなかった"; fi
}

# unexpected_lines <regex> <file>: the non-blank lines that do not match, as "<line number>:<text>".
# A grep failure is reported as an offending item, so a broken pattern cannot look like a pass.
unexpected_lines() {
  local out rc
  out=$(grep -vnE "$1" "$2"); rc=$?
  if (( rc > 1 )); then print -r -- "grep が終了コード $rc で失敗"; return; fi
  print -r -- "$out" | grep -vE '^[0-9]+:$' | cut -c1-70
}

# first_line <regex> <file>: the number of the first non-comment line that matches, or nothing.
first_line() {
  grep -nE -- "$1" "$2" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' | head -1 | cut -d: -f1
}

readonly install_sh="$ROOT/install.sh"
readonly common_sh="$ROOT/scripts/lib/common.sh"
readonly uninstall_sh="$ROOT/uninstall.sh"
readonly link_sh="$ROOT/scripts/link.sh"
readonly config_sh="$ROOT/scripts/config.sh"
readonly messages_sh="$ROOT/scripts/lib/messages.sh"
readonly brewfile="$ROOT/files/brew/Brewfile"
readonly mise_config="$ROOT/files/mise/config.toml"
readonly dock_apps="$ROOT/files/dock/apps.txt"
readonly config_example="$ROOT/config.ini.example"
readonly gitignore="$ROOT/.gitignore"
readonly claude_md="$ROOT/CLAUDE.md"
readonly -a script_files=(
  "$install_sh" "$uninstall_sh" "$ROOT/update_brewfile.sh" "$ROOT"/scripts/*.sh "$ROOT"/scripts/lib/*.sh
)

section "必要なファイル"
expect_none "チェックが読むファイルがすべてある" ${(f)"$(
  for f in "$install_sh" "$uninstall_sh" "$ROOT/update_brewfile.sh" "$link_sh" "$config_sh" "$messages_sh" \
           "$brewfile" "$mise_config" "$dock_apps" "$config_example" "$gitignore" "$claude_md"; do
    [[ -f "$f" ]] || print -r -- "${f#$ROOT/}"
  done
)"}

section "構文"
readonly -a syntax_targets=(
  "$install_sh" "$uninstall_sh" "$ROOT/update_brewfile.sh"
  "$ROOT"/scripts/*.sh "$ROOT"/scripts/lib/*.sh "$ROOT"/tests/*.zsh
  "$ROOT"/files/zsh/*
)
expect_none "スクリプトと zsh の設定が構文チェックを通る（${#syntax_targets} ファイル）" ${(f)"$(
  for f in $syntax_targets; do
    zsh -n "$f" 2>/dev/null || print -r -- "${f#$ROOT/}"
  done
)"}

section "セットアップの手順（install.sh）"
readonly -a steps=(${(f)"$(
  awk '/^scripts=\(/{f=1; next} f && /^\)/{exit} f{gsub(/[" \t]/, ""); if ($0 != "") print}' "$install_sh" 2>/dev/null
)"})
expect_some "install.sh の scripts 配列から手順を読み取れる" ${#steps}
expect_none "手順のスクリプトがすべて存在し、実行権限がある" ${(f)"$(
  for s in $steps; do
    [[ -f "$ROOT/scripts/$s" && -x "$ROOT/scripts/$s" ]] || print -r -- "scripts/$s"
  done
)"}
expect_none "scripts/ 直下のスクリプトがすべて手順に入っている" ${(f)"$(
  for f in "$ROOT"/scripts/*.sh; do
    (( ${steps[(Ie)${f:t}]} )) || print -r -- "scripts/${f:t}"
  done
)"}
expect_none "手順のスクリプトと update_brewfile.sh が set -e を持つ" ${(f)"$(
  for f in "$ROOT"/scripts/*.sh "$ROOT/update_brewfile.sh"; do
    grep -qx 'set -e' "$f" 2>/dev/null || print -r -- "${f#$ROOT/}"
  done
)"}
expect_none "ルート直下の 3 スクリプトに実行権限がある" ${(f)"$(
  for f in install.sh uninstall.sh update_brewfile.sh; do
    [[ -x "$ROOT/$f" ]] || print -r -- "$f"
  done
)"}
# xcode-select --install only opens a dialog and returns; git does not work until the tools are in place.
readonly init_sh="$ROOT/scripts/init.sh"
readonly clt_wait_line="$(first_line 'until xcode-select -p' "$init_sh")"
readonly git_line="$(first_line '(^|[[:space:]])git clone' "$init_sh")"
if [[ -n "$clt_wait_line" && -n "$git_line" && "$clt_wait_line" -lt "$git_line" ]]; then
  ok "init.sh が Xcode のツールの導入完了を待ってから git を使う"
else
  ng "init.sh が Xcode のツールの導入完了を待ってから git を使う" "行番号 — 待つ行: ${clt_wait_line:-無し} / git clone: ${git_line:-無し}"
fi
# ~/.zshrc is the interactive configuration: sourcing it brings hundreds of aliases (rm -i, ...) and options
# such as noclobber into a script, and it changes whenever a tool appends to it. The steps only need Homebrew
# on PATH, which use_homebrew (scripts/lib/common.sh) provides.
expect_none "手順のスクリプトが対話用の ~/.zshrc を読み込まない" ${(f)"$(
  for f in "$ROOT"/scripts/*.sh; do
    grep -nE '^[[:space:]]*(source|\.)[[:space:]]+(~|\$HOME|"\$HOME)/\.zshrc' "$f" 2>/dev/null | cut -d: -f1 | sed "s#^#${f#$ROOT/}:#"
  done
)"}
expect_none "Homebrew で入るコマンドを使う手順が、先に use_homebrew を呼ぶ" ${(f)"$(
  for f in "$ROOT"/scripts/*.sh; do
    [[ "${f:t}" == init.sh ]] && continue
    used=$(first_line '(^|[[:space:]])(brew|mise|xcodes|dockutil|install_xcode)([[:space:]]|$)' "$f")
    [[ -n "$used" ]] || continue
    ready=$(first_line '^use_homebrew$' "$f")
    [[ -n "$ready" && "$ready" -lt "$used" ]] || print -r -- "${f#$ROOT/}"
  done
)"}
# The file install.sh used to probe may not exist on a Mac that never set up Time Machine.
if grep -q 'has_full_disk_access' "$install_sh" 2>/dev/null && ! grep -q 'com.apple.TimeMachine' "$install_sh" 2>/dev/null; then
  ok "install.sh がフルディスクアクセスを has_full_disk_access で確かめる"
else
  ng "install.sh がフルディスクアクセスを has_full_disk_access で確かめる"
fi
# ~/.zprofile is a link into the Prezto checkout until link.sh replaces it, so appending to it edits Prezto.
expect_none "スクリプトが ~/.zprofile などに追記しない（必要な設定は files/ に持つ）" ${(f)"$(
  for f in $script_files; do
    grep -nE '>>[[:space:]]*"?(\$\{ZDOTDIR:-\$HOME\}|\$HOME|~)/\.z' "$f" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' |
      cut -d: -f1 | sed "s#^#${f#$ROOT/}:#"
  done
)"}
# Installing Xcode asks for an Apple ID in the terminal, so it comes after everything that runs unattended.
if [[ "${steps[-1]}" == xcode.sh ]]; then
  ok "xcode.sh（Apple ID の入力が要る）が手順の最後にある"
else
  ng "xcode.sh（Apple ID の入力が要る）が手順の最後にある" "手順: ${(j:,:)steps}"
fi
# An interrupted clone leaves ~/.zprezto without some of its modules, and the folder makes the next run skip the clone.
if [[ -n "$(first_line '^git .*submodule update --init --recursive' "$init_sh")" ]]; then
  ok "init.sh が Prezto の足りない部品を毎回補う（if の外にある）"
else
  ng "init.sh が Prezto の足りない部品を毎回補う（if の外にある）"
fi
# config.sh lists the packages with Homebrew, which init.sh installs.
if (( ${steps[(Ie)init.sh]} && ${steps[(Ie)init.sh]} < ${steps[(Ie)config.sh]} )); then
  ok "config.sh が init.sh（Homebrew の導入）より後にある"
else
  ng "config.sh が init.sh（Homebrew の導入）より後にある" "手順: ${(j:,:)steps}"
fi

section "リンクと削除の対応（link.sh / uninstall.sh）"
# One "<source under files/> <destination under ~/>" entry per call of the link function.
readonly -a links=(${(f)"$(
  sed -nE 's#^link "\$ROOT_DIR"/(files/[^ ]+) (~/[^ ]+)$#\1 \2#p' "$link_sh" 2>/dev/null
)"})
readonly -i link_lines=$(grep -c '^link ' "$link_sh" 2>/dev/null)
expect_some "link.sh からリンクを読み取れる" ${#links}
if (( ${#links} == link_lines )); then
  ok "link.sh の link 行をすべて解釈できる"
else
  ng "link.sh の link 行をすべて解釈できる" "link 行は $link_lines、解釈できたのは ${#links}"
fi
# ln replaces a file that is already there without a trace, or stops when it may not; the link function
# (scripts/lib/backup_link.sh) moves the file to backup/ first. Only that library calls ln.
readonly backup_link_sh="$ROOT/scripts/lib/backup_link.sh"
expect_none "スクリプトが ln を直接呼ばず、退避してからリンクする link 関数を使う" ${(f)"$(
  for f in ${script_files:#${(b)backup_link_sh}}; do
    grep -nE '^[[:space:]]*ln[[:space:]]' "$f" 2>/dev/null | cut -d: -f1 | sed "s#^#${f#$ROOT/}:#"
  done
)"}
expect_none "リンク元のファイルがすべてある" ${(f)"$(
  for l in $links; do
    [[ -f "$ROOT/${l%% *}" ]] || print -r -- "${l%% *}"
  done
)"}
# Only the paths handed to the rm statement count, not other mentions such as "source ~/.zshrc".
readonly -a removed=(${(f)"$(
  awk '/^rm -rf /{f=1} f{print} f && !/\\$/{f=0}' "$uninstall_sh" 2>/dev/null | grep -oE '~/[^ \\]+'
)"})
expect_some "uninstall.sh から削除対象を読み取れる" ${#removed}
expect_none "リンク先がすべて uninstall.sh の削除対象にある" ${(f)"$(
  for l in $links; do
    (( ${removed[(Ie)${l##* }]} )) || print -r -- "${l##* }"
  done
)"}
expect_none "サブフォルダへのリンクより前に、そのフォルダの mkdir -p がある" ${(f)"$(
  for l in $links; do
    dst="${l##* }"
    [[ "${dst:h}" == "~" ]] && continue
    mk=$(grep -nxF "mkdir -p ${dst:h}" "$link_sh" | head -1 | cut -d: -f1)
    ln=$(grep -nF " $dst" "$link_sh" | head -1 | cut -d: -f1)
    [[ -n "$mk" && -n "$ln" && "$mk" -lt "$ln" ]] || print -r -- "$dst"
  done
)"}

section "Brewfile"
readonly -i brew_lines=$(grep -cE '^(brew|cask|mas) ' "$brewfile" 2>/dev/null)
expect_some "Brewfile からパッケージを読み取れる" $brew_lines
# Homebrew reads the brew, cask and tap lines itself (brew bundle list), whatever options they carry.
# Only the App Store lines are read by config.sh: it needs the ID, because an app is skipped by ID.
expect_none "mas の行が「mas \"名前\", id: 数字」の形" ${(f)"$(
  awk '/^mas / && !/^mas "[^"]+", id: [0-9]+$/ { print NR ":" substr($0, 1, 60) }' "$brewfile" 2>/dev/null ||
    print -r -- "awk が失敗"
)"}
readonly -i bundle_list_calls=$(grep -cE '^[^#]*bundle list' "$config_sh" 2>/dev/null)
expect_some "config.sh が Homebrew 自身の一覧（brew bundle list）を使う" $bundle_list_calls
expect_none "brew・cask の行をスクリプトが正規表現で解析していない" ${(f)"$(
  for f in $script_files; do
    grep -nE '\^(brew|cask) ' "$f" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' |
      cut -d: -f1 | sed "s#^#${f#$ROOT/}:#"
  done
)"}
expect_none "同じ項目が重複していない" ${(f)"$(grep -vE '^(#|$)' "$brewfile" 2>/dev/null | sort | uniq -d)"}
# `brew bundle dump` leaves out formulae from a tap that is not trusted on the Mac, without an error, but still
# writes the tap line. A tap that nothing is installed from is the trace of such a gap.
readonly -a brew_taps=(${(f)"$(sed -nE 's/^tap "([^"]+)".*/\1/p' "$brewfile" 2>/dev/null)"})
expect_none "tap にはそこから入れる項目がある（dump が信頼していない tap の項目を省いていない）" ${(f)"$(
  for t in $brew_taps; do
    grep -qE "^(brew|cask) \"$t/" "$brewfile" || print -r -- "$t"
  done
)"}
# Without `trusted: true`, a new Mac refuses to install from a third-party tap.
expect_none "tap から入れる項目に trusted: true が付いている" ${(f)"$(
  grep -E '^(brew|cask) "[^"/]+/[^"/]+/[^"]+"' "$brewfile" 2>/dev/null | grep -v 'trusted: true' | cut -c1-70
)"}
# The formulae that wait for Xcode are named in a script; a renamed one would silently stop being deferred.
readonly -a xcode_formulae=(${=${"$(sed -nE 's/^XCODE_FORMULAE=\((.*)\)$/\1/p' "$ROOT/scripts/lib/xcode_formulae.sh" 2>/dev/null)"}})
expect_some "Xcode が要る formula の一覧を読み取れる" ${#xcode_formulae}
expect_none "Xcode が要る formula がすべて Brewfile にある" ${(f)"$(
  for n in $xcode_formulae; do grep -qE "^brew \"$n\"" "$brewfile" || print -r -- "$n"; done
)"}
expect_none "同じ名前の App Store アプリが無い（旧版が残っていない）" ${(f)"$(
  sed -nE 's/^mas "(.+)", id: [0-9]+$/\1/p' "$brewfile" 2>/dev/null | sort | uniq -d
)"}
if (( ! ${steps[(Ie)mise.sh]} )) || grep -qE '^brew "mise"' "$brewfile" 2>/dev/null; then
  ok "mise.sh が使う mise が Brewfile にある"
else
  ng "mise.sh が使う mise が Brewfile にある" 'brew "mise" の行が無い'
fi

section "mise の設定（files/mise/config.toml）"
readonly -a tools=(${(f)"$(
  awk '/^\[tools\]/{f=1; next} /^\[/{f=0} f && /^[^#]*=/{sub(/ *=.*/, ""); gsub(/"/, ""); print}' "$mise_config" 2>/dev/null
)"})
expect_some "[tools] からツールを読み取れる" ${#tools}
expect_none "各行がコメント・セクション名・「キー = 値」のいずれか" ${(f)"$(
  unexpected_lines '^(#.*|\[[a-z_.]+\]|("[^"]+"|[A-Za-z0-9_-]+) = .+)$' "$mise_config"
)"}
readonly -a npm_tools=(${(M)tools:#npm:*})
if (( ${#npm_tools} == 0 || ${tools[(Ie)node]} )); then
  ok "npm: で始まるツールがあるなら node もある"
else
  ng "npm: で始まるツールがあるなら node もある" "node が [tools] に無い"
fi

section "案内文（scripts/lib/messages.sh）"
# "<key> <number of %s / %d placeholders>" for every message assigned inside the given loader function.
message_table() {
  awk -v fn="$1" '
    $0 ~ "^" fn "\\(\\)" {f=1; next}
    f && /^}/ {exit}
    f && match($0, /^ *_MSG\[[a-z_]+\]=/) {
      key = substr($0, RSTART, RLENGTH); gsub(/^ *_MSG\[|\]=$/, "", key)
      value = substr($0, RSTART + RLENGTH)
      print key, gsub(/%[sd]/, "&", value)
    }
  ' "$messages_sh" 2>/dev/null | LC_ALL=C sort
}
readonly -a ja_table=(${(f)"$(message_table _load_ja)"}) en_table=(${(f)"$(message_table _load_en)"})
readonly -a ja_keys=(${ja_table%% *}) en_keys=(${en_table%% *})
# messages.sh itself is left out: its definitions would otherwise count as uses.
readonly -a message_users=(${script_files:#${(b)messages_sh}})
readonly -a used_keys=(${(f)"$(
  grep -ohE '_MSG\[[a-z_]+\]' $message_users 2>/dev/null | grep -oE '\[[a-z_]+\]' | tr -d '[]' | LC_ALL=C sort -u
)"})
expect_some "日本語の案内文を読み取れる" ${#ja_keys}
expect_some "英語の案内文を読み取れる" ${#en_keys}
expect_some "スクリプトが使う案内文のキーを読み取れる" ${#used_keys}
expect_none "日本語と英語でキーが一致している" ${ja_keys:|en_keys} ${en_keys:|ja_keys}
expect_none "同じキーの %s / %d の数が日本語と英語で一致している" ${${ja_table:|en_table}%% *}
expect_none "スクリプトが使うキーがすべて定義されている" ${used_keys:|ja_keys}
expect_none "定義されたキーがすべて使われている" ${ja_keys:|used_keys}

section "Dock（files/dock/apps.txt）"
readonly -i dock_lines=$(grep -c . "$dock_apps" 2>/dev/null)
expect_some "Dock のアプリを読み取れる" $dock_lines
# system_config.sh skips anything that is not an existing directory, so a malformed line disappears silently.
expect_none "各行が .app で終わる絶対パス" ${(f)"$(unexpected_lines '^/.+\.app$' "$dock_apps")"}
expect_none "同じアプリが重複していない" ${(f)"$(grep -v '^$' "$dock_apps" 2>/dev/null | sort | uniq -d)"}

section "マシン固有の設定（config.ini）"
# "<section> <key>" for every value a script reads, and for every value the template holds.
readonly -a config_reads=(${(f)"$(
  grep -ohE 'read_config "[a-z_]+" "[a-z_]+"' "$ROOT"/scripts/*.sh "$ROOT"/scripts/lib/*.sh 2>/dev/null |
    sed -E 's/read_config "([a-z_]+)" "([a-z_]+)"/\1 \2/' | LC_ALL=C sort -u
)"})
readonly -a config_example_keys=(${(f)"$(
  awk -F ' = ' '/^\[/{ section = substr($0, 2, length($0) - 2); next } NF == 2 { print section, $1 }' "$config_example" 2>/dev/null | LC_ALL=C sort -u
)"})
expect_some "スクリプトが読む config.ini のキーを読み取れる" ${#config_reads}
expect_some "config.ini.example のキーを読み取れる" ${#config_example_keys}
expect_none "読まれるキーがすべて config.ini.example の同じセクションにある" ${config_reads:|config_example_keys}
expect_none "読まれるセクションとキーをすべて config.sh が書き出す" ${(f)"$(
  for read in $config_reads; do
    grep -qF "echo \"[${read%% *}]\"" "$config_sh" 2>/dev/null || print -r -- "[${read%% *}]"
    grep -qF "echo \"${read##* } = " "$config_sh" 2>/dev/null || print -r -- "${read##* }"
  done | LC_ALL=C sort -u
)"}
# Sharing services and the sleep settings change how exposed and how awake a Mac is, so they are
# applied only when asked for in config.sh, never unconditionally.
readonly system_config_sh="$ROOT/scripts/system_config.sh"
if (( ${config_reads[(Ie)options xcode]} )); then
  ok "Xcode を入れるかどうかを config.ini の希望（options.xcode）で決める"
else
  ng "Xcode を入れるかどうかを config.ini の希望（options.xcode）で決める" "read_config \"options\" \"xcode\" が無い"
fi
expect_none "system_config.sh が共有とスリープの希望（options）を読む" ${(f)"$(
  for key in sharing never_sleep; do
    (( ${config_reads[(Ie)options $key]} )) || print -r -- "options.$key"
  done
)"}
# They sit inside the "if" of their group, so they are indented deeper than the group's own lines.
expect_none "共有とスリープの設定が条件の中にある（まとまりの直下に置かれていない）" ${(f)"$(
  grep -nE '^ {0,2}(sudo )?(launchctl|pmset) ' "$system_config_sh" 2>/dev/null | cut -c1-60
)"}
# launchctl enable accepts any name without an error. A name that is not the Label of the service leaves it
# disabled, and the bootstrap after it fails (the file name can differ: ssh.plist holds com.openssh.sshd).
readonly -a enabled_services=(${(f)"$(sed -nE 's#^ *sudo launchctl enable system/([^ ]+)$#\1#p' "$system_config_sh" 2>/dev/null)"})
readonly -a bootstrapped_services=(${(f)"$(
  sed -nE 's#^ *sudo launchctl bootstrap system (/[^ ]+\.plist).*#\1#p' "$system_config_sh" 2>/dev/null |
    while IFS= read -r plist; do plutil -extract Label raw "$plist" 2>/dev/null || print -r -- "読めない: $plist"; done
)"})
expect_some "有効にするサービスを読み取れる" ${#enabled_services}
expect_none "有効にするサービス名が、起動する plist の Label と一致する" ${enabled_services:|bootstrapped_services} ${bootstrapped_services:|enabled_services}

section "システム設定のまとまり（system_config.sh）"
# Under set -e one failing command would skip every setting after it. The settings are grouped into
# configure_* functions and each group is run through run_section (scripts/lib/sections.sh), so a
# failure ends only its own group.
readonly -a setting_groups=(${(f)"$(
  sed -nE 's/^(configure_[a-z_]+)\(\) \{$/\1/p' "$system_config_sh" 2>/dev/null
)"})
readonly -a run_groups=(${(f)"$(
  sed -nE 's/^run_section "[^"]+" (configure_[a-z_]+)$/\1/p' "$system_config_sh" 2>/dev/null
)"})
expect_some "system_config.sh から設定のまとまりを読み取れる" ${#setting_groups}
expect_none "定義したまとまりがすべて run_section で実行される" ${setting_groups:|run_groups} ${run_groups:|setting_groups}
# Without a type, defaults stores the value as a string, which settings that expect a number or a boolean ignore.
readonly -i defaults_writes=$(grep -cE '^[^#]*defaults( -currentHost)? write ' "$system_config_sh" 2>/dev/null)
expect_some "system_config.sh から defaults write の行を読み取れる" $defaults_writes
expect_none "defaults write の行がすべて型（-bool・-int・-float・-string・-dict-add）を持つ" ${(f)"$(
  grep -nE '^[^#]*defaults( -currentHost)? write ' "$system_config_sh" 2>/dev/null |
    grep -vE ' -(bool (true|false)|int -?[0-9]+|float -?[0-9.]+|string "[^"]*"|dict-add [A-Za-z]+ "[^"]*")$' | cut -c1-80
)"}
expect_none "設定のコマンドがまとまりの外（行頭）に無い" ${(f)"$(
  grep -nE '^(sudo|defaults|killall|dockutil|brew|defaultbrowser|mkdir|launchctl|pmset|scutil|configure_[a-z_]+)( |$)' "$system_config_sh" 2>/dev/null | cut -c1-60
)"}
# The file that carries the package selection from config.sh to brew.sh.
readonly skip_file="$(sed -nE 's#^BREW_SKIP_FILE="\$ROOT_DIR/([^"]+)"$#\1#p' "$common_sh" 2>/dev/null)"
if [[ -n "$skip_file" ]]; then
  ok "common.sh から選択結果の受け渡しファイルの名前を読み取れる（$skip_file）"
else
  ng "common.sh から選択結果の受け渡しファイルの名前を読み取れる"
fi
expect_none "マシン固有のファイルが .gitignore に入っている" ${(f)"$(
  for f in config.ini ${skip_file:-（受け渡しファイル）} .brew_after_xcode; do
    grep -qxF "$f" "$gitignore" 2>/dev/null || print -r -- "$f"
  done
)"}

section "vim"
# vimrc resolves its own symlink and loads the toml files next to it.
expect_none "vimrc と dein の toml が同じフォルダにある" ${(f)"$(
  for f in vimrc dein.toml dein_lazy.toml; do
    [[ -f "$ROOT/files/vim/$f" ]] || print -r -- "files/vim/$f"
  done
)"}

section "対話と中断"
# `read -q` takes one key and leaves the Enter that follows for the next question;
# confirm (scripts/lib/confirm.sh) reads the whole line.
readonly -i confirm_calls=$(grep -hE '(^|[^[:alnum:]_])confirm "' $script_files 2>/dev/null | grep -cvE '^[[:space:]]*#')
expect_some "confirm を使う確認の質問を読み取れる" $confirm_calls
expect_none "確認の質問に read -q を直接使っていない" ${(f)"$(
  for f in $script_files; do
    grep -nE '(^|[^[:alnum:]_])read[[:space:]]+-[[:alpha:]]*q' "$f" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' |
      cut -d: -f1 | sed "s#^#${f#$ROOT/}:#"
  done
)"}
# The cleanup has to be armed before the file that lifts the sudo password exists,
# and zsh skips the EXIT trap when a signal ends the script.
readonly sudoers_line="$(first_line 'sudo (tee|install|cp|mv) .*\$SUDOERS_TMP' "$install_sh")"
if [[ -n "$sudoers_line" ]]; then
  ok "install.sh から sudoers ファイルを置く行を読み取れる（$sudoers_line 行目）"
else
  ng "install.sh から sudoers ファイルを置く行を読み取れる"
fi
expect_none "後始末の trap（EXIT・INT・TERM）が sudoers ファイルを置く行より前にある" ${(f)"$(
  for sig in EXIT INT TERM; do
    armed=$(first_line "^trap .* $sig\$" "$install_sh")
    [[ -n "$armed" && -n "$sudoers_line" && "$armed" -lt "$sudoers_line" ]] || print -r -- "$sig"
  done
)"}
# uninstall.sh deletes packages and dotfiles and has no way back.
readonly uninstall_confirm_line="$(first_line '(^|[^[:alnum:]_])confirm "' "$uninstall_sh")"
readonly uninstall_delete_line="$(first_line '(brew uninstall|mas uninstall|npm -g rm|rm -rf|uninstall\.sh|brew bundle dump)' "$uninstall_sh")"
if [[ -n "$uninstall_confirm_line" && -n "$uninstall_delete_line" && "$uninstall_confirm_line" -lt "$uninstall_delete_line" ]]; then
  ok "uninstall.sh が何かを消す前に confirm で確認する"
else
  ng "uninstall.sh が何かを消す前に confirm で確認する" "行番号 — confirm: ${uninstall_confirm_line:-無し} / 最初の削除: ${uninstall_delete_line:-無し}"
fi
# mas is a Homebrew formula: once Homebrew is emptied, the App Store apps can no longer be removed.
readonly mas_uninstall_line="$(first_line 'mas uninstall' "$uninstall_sh")"
readonly brew_uninstall_line="$(first_line 'brew uninstall' "$uninstall_sh")"
if [[ -n "$mas_uninstall_line" && -n "$brew_uninstall_line" && "$mas_uninstall_line" -lt "$brew_uninstall_line" ]]; then
  ok "uninstall.sh が App Store アプリを Homebrew より先に消す"
else
  ng "uninstall.sh が App Store アプリを Homebrew より先に消す" "行番号 — mas uninstall: ${mas_uninstall_line:-無し} / brew uninstall: ${brew_uninstall_line:-無し}"
fi
# mise is missing when it was left out of the package selection or failed to install.
readonly mise_sh="$ROOT/scripts/mise.sh"
readonly mise_guard_line="$(first_line 'command -v mise' "$mise_sh")"
readonly mise_install_line="$(first_line '(^|[[:space:]])mise install' "$mise_sh")"
if (( ! ${steps[(Ie)mise.sh]} )); then
  ok "mise.sh が mise の有無を確かめてから mise install を呼ぶ（手順に無いので対象外）"
elif [[ -n "$mise_guard_line" && -n "$mise_install_line" && "$mise_guard_line" -lt "$mise_install_line" ]]; then
  ok "mise.sh が mise の有無を確かめてから mise install を呼ぶ"
else
  ng "mise.sh が mise の有無を確かめてから mise install を呼ぶ" "行番号 — command -v mise: ${mise_guard_line:-無し} / mise install: ${mise_install_line:-無し}"
fi

section "公開するファイル"
# The repository is public and its files are used on other Macs: a home folder is written as $HOME or ~.
expect_none "ホームフォルダの絶対パスを直書きしていない" ${(f)"$(
  grep -rnE '/Users/[A-Za-z0-9._-]+' "$ROOT/files" "$ROOT/scripts" "$install_sh" "$uninstall_sh" "$ROOT/update_brewfile.sh" 2>/dev/null |
    cut -d: -f1,2 | sed "s#^$ROOT/##"
)"}

section "説明（CLAUDE.md）"
readonly -a documented_steps=(${(f)"$(
  grep -oE '^[0-9]+\. `scripts/[a-z_]+\.sh`' "$claude_md" 2>/dev/null | grep -oE '[a-z_]+\.sh'
)"})
expect_some "CLAUDE.md から手順の一覧を読み取れる" ${#documented_steps}
if [[ "${(j:,:)documented_steps}" == "${(j:,:)steps}" ]]; then
  ok "CLAUDE.md の手順一覧が install.sh と同じ並び"
else
  ng "CLAUDE.md の手順一覧が install.sh と同じ並び" "CLAUDE.md: ${(j:,:)documented_steps} / install.sh: ${(j:,:)steps}"
fi
expect_none "リンク先がすべて CLAUDE.md に載っている" ${(f)"$(
  for l in $links; do
    grep -qF -- "${l##* }" "$claude_md" 2>/dev/null || print -r -- "${l##* }"
  done
)"}

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

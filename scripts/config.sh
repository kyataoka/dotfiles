#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"
source "$ROOT_DIR/scripts/lib/hostname.sh"

# config
new_config_file="$CONFIG_FILE"

# If the configuration file exists, ask the user if they want to overwrite it
# （上書きしない場合は既存の設定を使って続行し、パッケージ選択へ進む）
if [ ! -f "$new_config_file" ] || confirm "${_MSG[config_exists]}"; then
  # prompt
  echo "${_MSG[enter_settings]}"
  # The computer name has no default, so an empty answer is asked again
  computer_name=""
  while [ -z "$computer_name" ]; do
    read "computer_name?${_MSG[enter_computer_name]}" || exit 1
  done

  # Generate a default hostname based on the computer name (lowercase letters, digits and hyphens only)
  default_hostname=$(hostname_default "$computer_name")

  # An empty answer takes the default. A name scutil would refuse is asked again here,
  # because system_config.sh would otherwise stop halfway through.
  while true; do
    read "hostname?$(printf "${_MSG[enter_hostname]}" "$default_hostname")" || exit 1
    hostname="${hostname:-$default_hostname}"
    if is_hostname "$hostname"; then break; fi
    echo "${_MSG[invalid_hostname]}"
  done

  # The local hostname is a single word, so its default is the first part of the hostname
  default_local_hostname="${hostname%%.*}"
  while true; do
    read "local_hostname?$(printf "${_MSG[enter_local_hostname]}" "$default_local_hostname")" || exit 1
    local_hostname="${local_hostname:-$default_local_hostname}"
    if is_local_hostname "$local_hostname"; then break; fi
    echo "${_MSG[invalid_local_hostname]}"
  done

  # Sharing services and never sleeping suit a Mac that stays in one place, so each Mac chooses.
  # system_config.sh applies them only for "on".
  if confirm "${_MSG[enable_sharing]}"; then sharing=on; else sharing=off; fi
  if confirm "${_MSG[disable_sleep]}"; then never_sleep=on; else never_sleep=off; fi
  # Xcode is installed by xcode.sh at the very end, because it asks for an Apple ID
  if confirm "${_MSG[install_xcode]}"; then xcode=on; else xcode=off; fi

  # Display the new settings
  echo "${_MSG[new_settings]}"
  echo "computer_name = $computer_name"
  echo "hostname = $hostname"
  echo "local_hostname = $local_hostname"
  echo "sharing = $sharing"
  echo "never_sleep = $never_sleep"
  echo "xcode = $xcode"

  if ! confirm "${_MSG[save_config]}"; then
    echo "${_MSG[exit]}"
    exit 1
  fi

  # 新しい設定ファイルを作成し、設定を書き込む
  {
    echo "[name]"
    echo "computer_name = $computer_name"
    echo "hostname = $hostname"
    echo "local_hostname = $local_hostname"
    echo ""
    echo "[options]"
    echo "sharing = $sharing"
    echo "never_sleep = $never_sleep"
    echo "xcode = $xcode"
  } >| "$new_config_file"

  printf "${_MSG[config_saved]}\n" "$new_config_file"
fi

# パッケージ選択
echo ""
# App Store apps cannot be installed without being signed in, and that cannot be checked from a script
if grep -q '^mas ' "$BREWFILE"; then
  echo "${_MSG[mas_signin_notice]}"
fi
if [ ! -x "$BREW_BIN" ]; then
  # init.sh installs Homebrew before this script runs; without it the packages cannot be listed
  rm -f "$BREW_SKIP_FILE"
  echo "${_MSG[brew_missing]}"
elif confirm "${_MSG[select_packages]}"; then
  source "$ROOT_DIR/scripts/lib/checkbox.sh"
  source "$ROOT_DIR/scripts/lib/brew_skip.sh"
  # Without the exit, Ctrl-C would only restore the cursor and the selection would go on
  trap 'tput cnorm; tput sgr0; exit 130' INT TERM

  # Homebrew reads the Brewfile itself, so tap lines, comments and lines with options are fine
  # bundle_names <--formula|--cask>
  bundle_names() {
    HOMEBREW_NO_AUTO_UPDATE=1 "$BREW_BIN" bundle list "$1" --file="$BREWFILE" 2>/dev/null
  }
  if ! brew_names=$(bundle_names --formula) || ! cask_names=$(bundle_names --cask); then
    printf "${_MSG[brewfile_unreadable]}\n" "$BREWFILE"
    exit 1
  fi
  brew_items=(${(f)brew_names})
  cask_items=(${(f)cask_names})

  # App Store apps are skipped by ID (their names contain spaces), so name and ID come from the Brewfile lines
  mas_items=()
  typeset -A mas_ids
  while IFS= read -r line; do
    if [[ "$line" =~ '^mas "(.+)", id: ([0-9]+)' ]]; then
      # Two apps can share a name (an older and a newer edition). The screen and the skip list
      # go by the label, so a repeated name gets its ID appended.
      mas_label="${match[1]}"
      if (( ${+mas_ids[$mas_label]} )); then
        mas_label="${match[1]} (${match[2]})"
      fi
      mas_items+=("$mas_label")
      mas_ids+=("$mas_label" "${match[2]}")
    fi
  done < "$BREWFILE"

  selected_brew=()
  selected_cask=()
  selected_mas=()

  # ページ 1/3: CLIツール
  if (( ${#brew_items[@]} > 0 )); then
    if checkbox_select "${_MSG[select_cli]}" "[1/3]" "${_MSG[confirm_next]}" "${brew_items[@]}"; then
      selected_brew=("${CHECKBOX_RESULT[@]}")
    else
      echo "${_MSG[cancelled]}"
      exit 1
    fi
  fi

  # ページ 2/3: GUIアプリ
  if (( ${#cask_items[@]} > 0 )); then
    if checkbox_select "${_MSG[select_gui]}" "[2/3]" "${_MSG[confirm_next]}" "${cask_items[@]}"; then
      selected_cask=("${CHECKBOX_RESULT[@]}")
    else
      echo "${_MSG[cancelled]}"
      exit 1
    fi
  fi

  # ページ 3/3: App Storeアプリ
  if (( ${#mas_items[@]} > 0 )); then
    if checkbox_select "${_MSG[select_mas]}" "[3/3]" "${_MSG[confirm_done]}" "${mas_items[@]}"; then
      selected_mas=("${CHECKBOX_RESULT[@]}")
    else
      echo "${_MSG[cancelled]}"
      exit 1
    fi
  fi

  # 外された項目を保存する（brew.sh が brew bundle の「飛ばす指定」として渡す）
  tput clear
  brew_skip_lines >| "$BREW_SKIP_FILE"

  total=$(( ${#selected_brew[@]} + ${#selected_cask[@]} + ${#selected_mas[@]} ))
  printf "${_MSG[select_complete]}\n" "$total"
else
  # 全パッケージをインストール（前回の選択結果があれば削除）
  rm -f "$BREW_SKIP_FILE"
  echo "${_MSG[install_all]}"
fi

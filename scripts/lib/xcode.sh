#!/bin/zsh

# Xcode 本体を xcodes で入れる。source して install_xcode 関数を利用する
# 事前に common.sh・messages.sh・confirm.sh が source されている前提
#
# xcodes は Apple ID でサインインして Xcode をダウンロードする。Apple ID・パスワード・確認コードは
# 端末で尋ねられるので、この処理は放置では進まない

# _xcode_step_failed
# 失敗を知らせて、セットアップを続行するかを尋ねる。戻り値: 0=続行, 1=続行しない
_xcode_step_failed() {
  echo "${_MSG[xcode_install_failed]}"
  if ! confirm "${_MSG[continue_prompt]}"; then
    return 1
  fi
}

# install_xcode
# config.ini の [options] xcode が on のときだけ、最新の Xcode を入れて選択する。
# 導入に失敗したら（パスワードや確認コードの間違いなど）、やり直すかを尋ねる。
# 戻り値: 0=完了・対象外・失敗後に続行, 1=失敗して続行を断られた
install_xcode() {
  if [ "$(read_config "options" "xcode")" != "on" ]; then
    return 0
  fi

  # xcodes is missing when it was left out of the package selection or failed to install
  if ! command -v xcodes &> /dev/null; then
    echo "${_MSG[xcodes_missing]}"
    return 0
  fi

  # `xcodes installed` lists one version per line; an Xcode that is already there is not installed again
  if [[ "$(xcodes installed 2>/dev/null)" =~ '^[0-9]+\.' ]]; then
    echo "${_MSG[xcode_already_installed]}"
  else
    echo "${_MSG[xcode_signin_notice]}"
    # xcodes ends when the password or the verification code is mistyped, so it can be started again
    while ! xcodes install --latest --select; do
      echo "${_MSG[xcode_install_failed]}"
      if ! confirm "${_MSG[xcode_retry_prompt]}"; then
        confirm "${_MSG[continue_prompt]}"
        return
      fi
    done
  fi

  # Accept the license and install the components Xcode asks for on first launch.
  # xcodes does this itself after an install; an Xcode that was already there may still need it.
  if ! sudo xcodebuild -license accept || ! sudo xcodebuild -runFirstLaunch; then
    _xcode_step_failed
    return
  fi
}

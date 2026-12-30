# メッセージ定義（日本語/英語）
# macOS の言語設定に応じて自動切替

typeset -gA _MSG

_load_ja() {
  # install.sh
  _MSG[icloud_sync]="iCloud Driveの設定画面でDesktopとDocumentsの同期を有効にしてください。完了しましたか？ (y/n) "
  _MSG[terminal_fda_guide]="設定 > プライバシーとセキュリティ > フルディスクアクセス でTerminalを追加してください。\n（「プライバシーとセキュリティ」の一覧が開いた場合は、その中の「フルディスクアクセス」を選んでください）\n追加後、Terminalを再起動してから再度このスクリプトを実行してください。"
  _MSG[exit]="終了します..."
  _MSG[failed_to_run]="実行に失敗しました: %s"
  _MSG[sudo_failed]="sudo認証に失敗しました"
  _MSG[nopasswd_prompt]="セットアップ中のパスワード入力をスキップしますか？（一時的にsudoのパスワードを無効化します。セットアップ完了後に自動で元に戻ります） (y/n) "
  _MSG[nopasswd_enabled]="一時的なNOPASSWD設定を有効にしました"
  _MSG[nopasswd_removed]="一時的なNOPASSWD設定を削除しました"
  _MSG[nopasswd_stale_removed]="前回のセットアップで残っていたNOPASSWD設定を削除しました"
  _MSG[nopasswd_failed]="NOPASSWD設定を有効にできませんでした。パスワードを求められたら入力してください"
  _MSG[restart_prompt]="システムを再起動しますか？ (y/n) "

  # uninstall.sh
  _MSG[uninstall_warning]="Homebrewの全パッケージとHomebrew本体、App Storeアプリ、グローバルnpmパッケージ、mise・Rustのデータ、ホームのドットファイルを削除します。\nシステム設定は元に戻りません。"
  _MSG[uninstall_prompt]="本当にアンインストールしますか？ (y/n) "

  # init.sh
  _MSG[clt_waiting]="Xcode Command Line Toolsのインストールが終わるのを待っています。表示されたダイアログでインストールを進めてください..."

  # link.sh
  _MSG[backed_up]="既存の %s を %s に退避しました"

  # brew.sh
  _MSG[brew_bundle_failed]="一部のパッケージのインストールに失敗しました"
  _MSG[continue_prompt]="セットアップを続行しますか？ (y/n) "

  # mise.sh
  _MSG[mise_missing]="miseが見つからないため、ランタイムのインストールをスキップします"
  _MSG[mise_install_failed]="一部のランタイムのインストールに失敗しました"

  # xcode.sh
  _MSG[xcodes_missing]="xcodesが見つからないため、Xcodeのインストールをスキップします"
  _MSG[xcode_already_installed]="Xcodeは既にインストールされています"
  _MSG[xcode_signin_notice]="Xcodeをインストールします。Apple ID・パスワード・確認コードを尋ねられたら入力してください（ダウンロードには時間がかかります）"
  _MSG[xcode_formulae_deferred]="Xcodeが必要なため、Xcodeのあとにインストールします: %s"
  _MSG[xcode_formulae_waiting]="Xcodeが無いため、次のパッケージは入れていません（Xcodeを入れたあとに scripts/xcode.sh を実行すると入ります）: %s"
  _MSG[xcode_retry_prompt]="Xcodeのインストールをもう一度試しますか？ (y/n) "
  _MSG[xcode_install_failed]="Xcodeのインストールまたは初期設定に失敗しました"

  # system_config.sh
  _MSG[chrome_missing]="Google Chromeが見つからないため、既定のブラウザの変更をスキップします"
  _MSG[sections_failed]="次の設定は途中で失敗しました（ほかの設定は実行済みです）: %s"

  # config.sh
  _MSG[config_exists]="設定ファイルが既に存在します。上書きしますか？ (y/n) "
  _MSG[enter_settings]="新しい設定を入力してください:"
  _MSG[enter_computer_name]="コンピュータ名を入力: "
  _MSG[enter_hostname]="ホスト名を入力 (デフォルト: %s): "
  _MSG[enter_local_hostname]="ローカルホスト名を入力 (デフォルト: %s): "
  _MSG[invalid_hostname]="ホスト名に使えるのは、英数字・ハイフン・ピリオドだけです（先頭と末尾は英数字）"
  _MSG[invalid_local_hostname]="ローカルホスト名に使えるのは、英数字とハイフンだけです（先頭と末尾は英数字）"
  _MSG[new_settings]="新しい設定:"
  _MSG[enable_sharing]="ファイル共有・画面共有・リモートログインを有効にしますか？ (y/n) "
  _MSG[disable_sleep]="スリープを無効にしますか？（常に起動したままにするMac向け） (y/n) "
  _MSG[install_xcode]="Xcodeをインストールしますか？（最後にApple IDでのサインインが必要です） (y/n) "
  _MSG[save_config]="新しい設定を保存しますか？ (y/n) "
  _MSG[config_saved]="設定を保存しました: '%s'"
  _MSG[mas_signin_notice]="App Storeアプリを入れるには、今のうちにApp Storeにサインインしておいてください（未サインインだと導入に失敗します）"
  _MSG[select_packages]="インストールするパッケージを選択しますか？ (y/n) "
  _MSG[select_cli]="CLIツールを選択してください:"
  _MSG[select_gui]="GUIアプリを選択してください:"
  _MSG[select_mas]="App Storeアプリを選択してください:"
  _MSG[confirm_next]="Enter:次へ"
  _MSG[confirm_done]="Enter:確定"
  _MSG[cancelled]="キャンセルされました"
  _MSG[select_complete]="パッケージ選択完了: %d 件を選択しました"
  _MSG[install_all]="全パッケージをインストールします"
  _MSG[brew_missing]="Homebrewが見つからないため、パッケージの選択をスキップします"
  _MSG[brewfile_unreadable]="Brewfileを読み取れませんでした: %s"

  # checkbox.sh
  _MSG[checkbox_help]="↑↓:移動  Space:選択/解除  a:全選択  n:全解除  %s  q:キャンセル"
  _MSG[scroll_up]="▲ 他 %d 件"
  _MSG[scroll_down]="▼ 他 %d 件"
  _MSG[selected_count]="%d/%d 選択中"

  # confirm.sh
  _MSG[confirm_hint]="y か n を入力して Enter を押してください"
}

_load_en() {
  # install.sh
  _MSG[icloud_sync]="Please enable Desktop and Documents sync in iCloud Drive settings. Done? (y/n) "
  _MSG[terminal_fda_guide]="Please add Terminal in Settings > Privacy & Security > Full Disk Access.\n(If the list of Privacy & Security opens instead, choose Full Disk Access in it)\nAfter adding, restart Terminal and run this script again."
  _MSG[exit]="Exiting..."
  _MSG[failed_to_run]="Failed to run %s"
  _MSG[sudo_failed]="sudo authentication failed"
  _MSG[nopasswd_prompt]="Skip password prompts during setup? (Temporarily disables sudo password. Will be reverted automatically after setup.) (y/n) "
  _MSG[nopasswd_enabled]="Temporary NOPASSWD setting enabled"
  _MSG[nopasswd_removed]="Temporary NOPASSWD setting removed"
  _MSG[nopasswd_stale_removed]="Removed a temporary NOPASSWD setting left over from a previous run"
  _MSG[nopasswd_failed]="Could not enable the temporary NOPASSWD setting. Enter your password when asked."
  _MSG[restart_prompt]="Do you want to restart the system now? (y/n) "

  # uninstall.sh
  _MSG[uninstall_warning]="This removes every Homebrew package and Homebrew itself, App Store apps, global npm packages, the data of mise and Rust, and the dotfiles in your home folder.\nSystem settings are not restored."
  _MSG[uninstall_prompt]="Do you really want to uninstall? (y/n) "

  # init.sh
  _MSG[clt_waiting]="Waiting for the Xcode Command Line Tools to finish installing. Follow the dialog that opened..."

  # link.sh
  _MSG[backed_up]="Moved the existing %s to %s"

  # brew.sh
  _MSG[brew_bundle_failed]="Some packages failed to install"
  _MSG[continue_prompt]="Do you want to continue setup? (y/n) "

  # mise.sh
  _MSG[mise_missing]="mise was not found; skipping the installation of runtimes"
  _MSG[mise_install_failed]="Some runtimes failed to install"

  # xcode.sh
  _MSG[xcodes_missing]="xcodes was not found; skipping the installation of Xcode"
  _MSG[xcode_already_installed]="Xcode is already installed"
  _MSG[xcode_signin_notice]="Installing Xcode. Enter your Apple ID, password and verification code when asked (the download takes a while)"
  _MSG[xcode_formulae_deferred]="These need Xcode and will be installed after it: %s"
  _MSG[xcode_formulae_waiting]="Not installed because there is no Xcode (run scripts/xcode.sh after installing it): %s"
  _MSG[xcode_retry_prompt]="Do you want to try installing Xcode again? (y/n) "
  _MSG[xcode_install_failed]="Installing or setting up Xcode failed"

  # system_config.sh
  _MSG[chrome_missing]="Google Chrome was not found; skipping the default browser change"
  _MSG[sections_failed]="These groups of settings failed part-way (the other groups were applied): %s"

  # config.sh
  _MSG[config_exists]="Configuration file already exists. Do you want to overwrite it? (y/n) "
  _MSG[enter_settings]="Please enter the new settings for your configuration file:"
  _MSG[enter_computer_name]="Enter computer_name: "
  _MSG[enter_hostname]="Enter hostname (default: %s): "
  _MSG[enter_local_hostname]="Enter local_hostname (default: %s): "
  _MSG[invalid_hostname]="A host name may only contain letters, digits, hyphens and periods (starting and ending with a letter or digit)"
  _MSG[invalid_local_hostname]="A local host name may only contain letters, digits and hyphens (starting and ending with a letter or digit)"
  _MSG[new_settings]="New settings:"
  _MSG[enable_sharing]="Turn on file sharing, screen sharing and remote login? (y/n) "
  _MSG[disable_sleep]="Turn off sleep? (for a Mac that stays on all the time) (y/n) "
  _MSG[install_xcode]="Do you want to install Xcode? (It asks you to sign in with your Apple ID at the end) (y/n) "
  _MSG[save_config]="Do you want to save the new configuration? (y/n) "
  _MSG[config_saved]="New configuration saved to '%s'"
  _MSG[mas_signin_notice]="To install App Store apps, make sure you are signed in to the App Store now (they fail to install otherwise)"
  _MSG[select_packages]="Do you want to select packages to install? (y/n) "
  _MSG[select_cli]="Select CLI tools:"
  _MSG[select_gui]="Select GUI applications:"
  _MSG[select_mas]="Select App Store applications:"
  _MSG[confirm_next]="Enter: Next"
  _MSG[confirm_done]="Enter: Confirm"
  _MSG[cancelled]="Cancelled"
  _MSG[select_complete]="Package selection complete: %d selected"
  _MSG[install_all]="Installing all packages"
  _MSG[brew_missing]="Homebrew was not found; skipping the package selection"
  _MSG[brewfile_unreadable]="Could not read the Brewfile: %s"

  # checkbox.sh
  _MSG[checkbox_help]="↑↓:Move  Space:Toggle  a:All  n:None  %s  q:Cancel"
  _MSG[scroll_up]="▲ %d more above"
  _MSG[scroll_down]="▼ %d more below"
  _MSG[selected_count]="%d/%d selected"

  # confirm.sh
  _MSG[confirm_hint]="Please type y or n, then press Enter"
}

# 言語判定
if defaults read -g AppleLanguages 2>/dev/null | head -2 | grep -q '"ja'; then
  _load_ja
else
  _load_en
fi

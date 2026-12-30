# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## プロジェクト概要

macOS（Apple Silicon 前提。`/opt/homebrew` をハードコード）のドットファイル管理と初期セットアップ自動化リポジトリ。すべて zsh スクリプトで、Homebrew・mise・Prezto の導入から macOS のシステム設定までを一括で行う。

もともとは vim・tmux の設定だけを置く純粋なドットファイルリポジトリだった（2019 年。当時の `install.sh` は `ln -s` 2 行）。2023-06 にセットアップスクリプト群を足して環境復元用のリポジトリになり（当初の入口は `Makefile`）、2024-05 からは `./install.sh` で復元する。詳細は末尾の「経緯」。

## コマンド

```bash
./install.sh          # フルセットアップ（対話式）
./update_brewfile.sh  # 現在の Homebrew 構成で files/brew/Brewfile を上書き再生成
./uninstall.sh        # パッケージとドットファイルの削除
zsh tests/run_all.zsh           # 下のテストを全部まとめて実行する（数分）
zsh tests/check.zsh             # 整合性チェック（ファイルを読むだけ。どこにも書き込まない）
zsh tests/confirm_test.zsh      # 確認の質問（confirm）の動作テスト（パイプで答えを流す。どこにも書き込まない）
zsh tests/brew_skip_test.zsh    # 選択結果を brew bundle に渡す関数の動作テスト（変数とパイプだけ。どこにも書き込まない）
zsh tests/common_test.zsh       # read_config と use_homebrew の動作テスト（config.ini.example を読むだけ。どこにも書き込まない）
zsh tests/permissions_test.zsh  # フルディスクアクセスの判定の動作テスト（リポジトリのファイルを開くだけ。どこにも書き込まない）
zsh tests/hostname_test.zsh     # ホスト名の初期値と検証の動作テスト（文字列だけ。どこにも書き込まない）
zsh tests/sections_test.zsh     # 設定のまとまりを独立に実行する関数の動作テスト（表示するだけ。どこにも書き込まない）
zsh tests/xcode_formulae_test.zsh  # Xcode が要る formula を後回しにする関数の動作テスト（brew は代役。一時フォルダだけに書く）
zsh tests/xcode_test.zsh        # Xcode を入れる流れの動作テスト（xcodes と sudo は代役。何も入れない）
python3 tests/config_scenarios.py  # config.sh の複製を一時フォルダで動かすシナリオテスト（数分。下の注意を参照）
python3 tests/link_scenarios.py    # link.sh の複製を、一時フォルダをホームにして動かすシナリオテスト（下の注意を参照）
```

テストが確かめるのは、構文、ファイル同士の食い違いが無いこと、`scripts/lib/` の関数の動作、`scripts/config.sh` の対話の流れ、`scripts/link.sh` のリンクと退避まで。それ以外のセットアップスクリプトを実際に動かすテストとドライランの仕組みは無いので、セットアップが新しい Mac で動くかどうかは分からない。

**ほとんどのスクリプトは実行中の Mac 本体を書き換える**（リポジトリ内にしか書かないのは `scripts/config.sh` だけ）。動作確認のために実行せず、ユーザーの明示的な指示があるときだけ実行する。変更の検証は読解と上のテストに留め、変更のたびに実行して FAIL が無いことを確かめる。`tests/config_scenarios.py` と `tests/link_scenarios.py` だけは実物のスクリプトを動かすが、動かすのは一時フォルダに複製した `scripts/config.sh` と `scripts/link.sh` で、書き込みは一時フォルダの中に限られる（それぞれ 2026-12-23 と 12-24 にユーザーが許可した方法。`config.sh` は `brew` を一覧の読み取りにしか使わず、`link.sh` は `HOME` を一時フォルダに向けて動かす）。ほかのスクリプトを確かめたいときは、該当部分だけを抜き出し、`sudo` などを記録するだけの代役に差し替えた模型で確かめる。

- `install.sh` — 任意で `/etc/sudoers.d/dotfiles_nopasswd` を一時作成し（終了時に削除。下の「パスワード省略」を参照）、最後に再起動を尋ねる
- `scripts/system_config.sh` — `scutil`・`defaults write`（外観、キーボード、日本語入力、トラックパッド、マウス、アクセシビリティ、Finder、Dock、メニューバー、ウインドウ、Terminal など）、Dock の全消去と再構築、既定ブラウザの変更。`config.ini` で選ばれた場合だけ、共有機能の有効化（`launchctl`）とスリープの無効化（`pmset`）
- `uninstall.sh` — 最初に確認を取り、`y` のときだけ進む。現在の Homebrew 構成を `backup/Brewfile_backup_<日時>` にダンプしたうえで、MAS アプリ・Homebrew の全パッケージ・グローバル npm パッケージ・Homebrew 本体・`~/` のドットファイル・mise のデータ（`~/.local/share/mise` など）・Rust（`~/.rustup`・`~/.cargo`）を削除する。`system_config.sh` が加えたシステム設定は元に戻さない。MAS アプリの削除には `mas`（Homebrew で入る）と root が要るので、Homebrew の全削除より前に `sudo mas uninstall` で行う
- `update_brewfile.sh` — `brew update` を実行し、Brewfile を上書きする

## アーキテクチャ

### セットアップフロー

`install.sh` は前段で Terminal のフルディスクアクセスを確認し（`has_full_disk_access`。権限が無いと開けないファイルを 2 つ試し、どちらかを開ければ「あり」とする）（無ければ設定画面を開いて終了）、iCloud の Desktop/Documents 同期を手動で済ませたか尋ね（ここは自動化できていない）、sudo の keep-alive と `caffeinate` を開始する。その後 `scripts` 配列の順に以下を実行する：

1. `scripts/init.sh` — Xcode CLI Tools（導入の完了を待つ）、Rosetta 2、Prezto、Homebrew
2. `scripts/config.sh` — コンピュータ名・ホスト名と、共有機能・スリープ無効・Xcode の希望を尋ねて `config.ini` に保存し、続けてインストールするパッケージを選択させる（任意）
3. `scripts/link.sh` — `files/` の設定ファイルを `~/` へリンクする（置き換えられる既存のファイルは `backup/` へ退避する）
4. `scripts/brew.sh` — `brew bundle`
5. `scripts/mise.sh` — `mise install`（`files/mise/config.toml` に書いた Node.js・Go・Flutter・Java・Rust と、pnpm・yarn・ccstatusline）
6. `scripts/system_config.sh` — macOS システム設定
7. `scripts/xcode.sh` — 希望された場合だけ、`xcodes` で最新の Xcode を入れて選択する

- `config.sh` はパッケージの一覧を Homebrew に読ませるので、Homebrew を入れる `init.sh` より後に置く。初回だけ、名前と選択の質問が Homebrew の導入のあとになる（質問を最初にまとめるより、Brewfile を Homebrew 自身に読ませることを優先した）。
- `xcode-select --install` はインストーラを開くだけで戻ってくる。`init.sh` は `xcode-select -p` が通るまで待ってから、`git` を使う Prezto と Homebrew の導入へ進む（リポジトリを git 以外の方法で入手した Mac では、この時点でまだ `git` が使えない）。
- **Xcode** — `init.sh` が入れるのは Command Line Tools だけ。Xcode 本体は、Brewfile で入る `xcodes` を使って最後の `xcode.sh` が入れる（`xcodes install --latest --select`）。Apple ID・パスワード・確認コードを端末で尋ねられ、ダウンロードも長いので、放置で進むほかの手順が全部終わったあとに置いている。既に Xcode があれば入れ直さず、ライセンスの同意と初回起動時の追加コンポーネントの導入（`xcodebuild -runFirstLaunch`）だけ行う。`xcodes` が無い場合（選択で外された・導入に失敗した）は案内を出して飛ばす。App Store 版の Xcode は `7b66628` で Brewfile から外してある。`init.sh` に残した `sudo xcodebuild -license accept || true` は、Xcode が既に選択されている Mac（セットアップ済みの Mac での再実行）で、同意前の `git` が動かないのを避けるためのもの。
- 各ステップは source ではなく**別プロセス**として実行される。ステップを追加するときは実行権限と `scripts` 配列への追記が必要。
- `init.sh` の Prezto の導入は、`~/.zprofile`・`~/.zshrc`・`~/.zpreztorc` などを Prezto の取得物（`~/.zprezto/runcoms/`）へのリンクにする（`link_prezto_runcoms`。取得の途中で中断すると部品（submodule）が欠けたまま「導入済み」と判断されるので、`git submodule update --init --recursive` を毎回実行して補う。リンクも毎回実行し、既にリンクのものは触らず、通常のファイルは `backup/` へ退避してから張る。以前は `ln -s` で、ほかのアプリが作った `~/.zprofile` などがあるとそこで止まり、再実行しても残りが張られなかった）。そのうち `~/.zshrc` と `~/.zpreztorc` は、あとで `link.sh` がこのリポジトリのファイルへのリンクに張り替える。`~/.zprofile` などは Prezto へのリンクのままなので、追記すると Prezto の取得物を書き換えることになる。スクリプトからは追記しない。Prezto の `zprofile` は `/opt/homebrew` の `bin` と `sbin` を PATH の先頭に入れるので、以前追記していた `brew shellenv` の行は何も出力していなかった（PATH の先頭が既にそうなっていると、`brew shellenv` は何も出さない）。
- シェルの状態はステップ間で引き継がれない。Homebrew で入るコマンド（`brew`・`mise`・`xcodes` など）を使う手順は、冒頭で `use_homebrew`（`common.sh`）を呼んで PATH に入れる。手順のスクリプトは `~/.zshrc` を読まない。`~/.zshrc` は対話用の設定で、読むと 278 個の別名（`rm` が `rm -i` になるなど）と `noclobber` などのオプションがスクリプトに付き、ツールが追記するたびに中身が変わるため。`link.sh` より前に動く `config.sh` は、`common.sh` の `BREW_BIN`（絶対パス）で `brew` を呼ぶ。`uninstall.sh` だけは、`npm` など実行時ツールの PATH も要るので `~/.zshrc` を読む。
- `set -e` があるのは `scripts/*.sh` と `update_brewfile.sh`。`install.sh`（`run_script` が失敗時に停止させる）と `uninstall.sh` には無い。`system_config.sh` だけは、設定を `configure_*` という関数（まとまり）に分け、`run_section` で 1 つずつサブシェルの中で実行する。失敗したまとまりは失敗したコマンドで止まるが、後ろのまとまりは実行され、最後に失敗したまとまりの名前を表示して続行するかを尋ねる。まとまりの最後のコマンドが失敗で終わると失敗に数えられるので、`configure_*` の最後は成功で終わる書き方にする。
- **パスワード省略** — `install.sh` は希望されたら、sudo のパスワードを不要にする規則を `/etc/sudoers.d/dotfiles_nopasswd` に置く。Homebrew は管理者権限が要る処理の前に sudo の認証の記録を自分で消すので（`brew` 同梱の `utils/sudo.sh` の `--reset-timestamp`。Homebrew 7.0.19 のソースを読んだ結果で、実行して確かめてはいない）、keep-alive は brew には効かない。
  - 規則には 24 時間の期限（`NOTAFTER`）を書く。下書きを一時ファイルに作って `visudo -c` で検査してから置く（壊れたファイルを `/etc/sudoers.d` に置くと sudo 自体が動かなくなる）。期限後に規則が無効になることは実機で確かめていない。
  - 後始末（`cleanup`）は EXIT・INT・TERM の trap で呼ぶ。zsh は Ctrl-C や `kill` で終わるとき EXIT trap を実行しないので、INT と TERM を `exit` に変えている。ウインドウを閉じた場合（HUP）は zsh が EXIT trap を実行するので trap は足していない。trap はファイルを置く行より前に仕掛け、`cleanup` の中では信号を無視する（途中の Ctrl-C で削除が止まらないように）。
  - 強制終了や電源断で残ったファイルは、次回の起動時に削除する。
- **確認の質問** — `(y/n)` の質問は `scripts/lib/confirm.sh` の `confirm` を使い、`read -q` を直接使わない。`read -q` は 1 文字だけ読むので、続けて押された Enter が次の入力に流れる（次の質問が「いいえ」になる、コンピュータ名が空になる、選択画面の 1 ページ目が確定する）。
- **道具が無い場合** — パッケージ選択で外されたか導入に失敗した道具に、後の手順が頼らないようにする。`mise.sh` は mise が無ければ案内を出して正常終了し、`system_config.sh` は Chrome が無ければ既定ブラウザの変更だけ飛ばす（`defaultbrowser` は未導入のブラウザを指定するとエラー終了し、`set -e` で以降の設定が 1 つも入らなくなる）。

### `scripts/lib/`（source して使う共有部品）

- `common.sh` — `ROOT_DIR`・`CONFIG_FILE`・`BREWFILE`・`BREW_SKIP_FILE`・`BREW_BIN` と `read_config <section> <key>`・`use_homebrew`（`brew shellenv` で Homebrew のコマンドを PATH に入れる）。`read_config` はキーを完全一致で、指定したセクションの中だけから探し、見つからなければ何も出力しない。source されたファイル内の `$0` がそのファイル自身を指すという zsh 固有の挙動で `ROOT_DIR` を求めている。ルート直下の 3 スクリプトはこれを使わず、自前でルートを求める。
- `messages.sh` — プロンプトや案内文は連想配列 `_MSG` 経由。`AppleLanguages` の先頭が `ja` なら日本語、それ以外は英語。文言を足すときは `_load_ja` と `_load_en` の両方に同じキーを追加する。
- `checkbox.sh` — 外部ツール不要のチェックボックス TUI。`checkbox_select` の結果は `CHECKBOX_RESULT` 配列に入る。先に `messages.sh` を source しておく必要がある。`config.sh` は選択画面の間、Ctrl-C でカーソルを戻して終了する trap を仕掛ける（終了しない trap だと選択が続き、終わった直後に親の `install.sh` が止まる）。
- `brew_skip.sh` — `brew_skip_lines` は選択画面の配列（`brew_items` と `selected_brew` など）から、外された項目を 3 行で出力する。`brew_skip_export` はその 3 行を標準入力から読み、`HOMEBREW_BUNDLE_*_SKIP` を export する。配列の差 `${a:|b}` は引用符の中に書くと効かず、全項目が「外された」扱いになる（導入時に実際に起きた）。
- `backup_link.sh` — `link <ファイル> <リンク先>` は、リンク先に通常のファイルやフォルダがあれば `backup/dotfiles_<日時>/` へ移してからリンクする。`link_prezto_runcoms` は Prezto の runcoms をホームへリンクする。`ln` を直接呼ぶのはこのファイルだけ。
- `permissions.sh` — `open_full_disk_access_settings` は設定アプリのフルディスクアクセスのページを開く。以前の 1 回だけの `open`（旧 ID の `com.apple.preference.security`）では「プライバシーとセキュリティ」で止まったため、今の ID を使い、アプリを開いて 3 秒待ってからページを開き直す。macOS 27.3.1 では `Privacy_AllFiles` を指定しても「プライバシーとセキュリティ」の一覧で止まる（27.2.1 では開く）。直接開ける別の名前は見つかっていないので、案内文で「フルディスクアクセス」を選んでもらう。同じ一覧の「システムとアプリの保護の上書き」（`Privacy_Accessibility` で開く）は別の権限なので、代わりに開かないこと（`c08be9e` で誤って開くようにし、直後に戻した）。`has_full_disk_access` は、フルディスクアクセスが無いと開けないファイル（ユーザーの権限データベースと、Time Machine の設定ファイル）のどちらかを開ければ 0 を返す。以前は Time Machine の設定ファイルだけで判定していたが、Time Machine を設定していない Mac にそのファイルがあるかを確かめられていないので、どの Mac にもあるはずのファイルを足した（保護されたファイルが実際に拒否されることは、スクリプトからは試せない）。
- `xcode_formulae.sh` — Xcode 本体が無いと導入に失敗する formula（`XCODE_FORMULAE`: `swiftlint`・`idb-companion`）を後回しにする。`brew.sh` は Xcode が無ければこれを飛ばして `.brew_after_xcode`（gitignore 対象）に書き留め、`xcode.sh` が Xcode のあとに Brewfile の行のまま入れて、書き留めを消す。Xcode を入れなかった場合や失敗した場合は書き留めが残るので、あとで `scripts/xcode.sh` だけ実行すれば入る。
- `xcode.sh` — `install_xcode` は `config.ini` の `[options] xcode` が `on` のときだけ、上の「Xcode」の流れを実行する。導入に失敗したら（`xcodes` は確認コードなどを間違えると終了する）やり直すかを尋ね、断ると続行するかを尋ねる。`xcodes installed` の出力が版の番号で始まれば「導入済み」と判断する。
- `sections.sh` — `run_section <名前> <関数>` は関数をサブシェルの中で `set -e` 付きで実行し、失敗したら名前を `FAILED_SECTIONS` に入れる。`report_failed_sections` は失敗があれば名前を表示して 1 を返す。サブシェルを `( … ) || …` の形で受けると、サブシェルの中でも失敗が無視されて最後まで実行されてしまうので、`run_section` の中だけ `set -e` を外して終了コードを別の文で調べている。
- `hostname.sh` — `hostname_default <コンピュータ名>` はホスト名の初期値を作る（小文字にし、空白をハイフンに変え、英数字とハイフン以外を捨てる）。`is_local_hostname` は英数字とハイフンだけの 1 語か、`is_hostname` はそれをピリオドでつないだ形かを確かめる。`scutil --set LocalHostName` はこの形以外を受け付けないはずで（実行して確かめてはいない）、通すと `system_config.sh` が途中で止まるので、`config.sh` が保存前に聞き直す。
- `confirm.sh` — `confirm <質問>` は 1 行読み、`y`・`yes`（全角の `ｙ` も可）なら 0、`n`・`no` なら 1 を返す。それ以外は案内を出して聞き直し、入力が尽きたら 1 を返す。先に `messages.sh` を source しておく必要がある。

### ファイルをまたぐ結合

- **パッケージ選択** — App Store アプリの導入には App Store へのサインインが要るが、最近の macOS ではサインイン済みかをコマンドから確かめられないので、`config.sh` が選択の質問の前に案内を出すだけにしている。`config.sh` は選択画面に出す項目を、CLI ツールとアプリは `brew bundle list --formula`・`--cask` から、App Store アプリは Brewfile の `mas "名前", id: 数字` の行から取る（同じ名前のアプリが 2 つあるときは、2 つ目以降の表示名に ID を付けて区別する。飛ばす指定は空白区切りなので空白を含むアプリ名は書けず ID で渡すが、`brew bundle list --mas` は名前しか返さないため）。外された項目は `.brew_skip`（gitignore 対象。`brew`・`cask`・`mas` の 3 行に、名前または ID を空白区切りで書く。形は `scripts/lib/brew_skip.sh` が決める）に書き出す。`brew.sh` はこのファイルがあれば `HOMEBREW_BUNDLE_BREW_SKIP`・`HOMEBREW_BUNDLE_CASK_SKIP`・`HOMEBREW_BUNDLE_MAS_SKIP` に入れ、Brewfile 全体を `brew bundle` に渡す。Brewfile を書き換えないので、tap の行・コメント・オプション付きの行があってもよい。`brew bundle` が失敗しても即終了せず、続行するかを尋ねる。`.brew_skip` は完走時（失敗後に続行を選んだ場合を含む）に削除され、続行を断って終了した場合は残る。
- **Brewfile** — `update_brewfile.sh` が `brew bundle dump --force` で丸ごと再生成する。Homebrew 7.0.19 の dump は tap の行、説明のコメント、`trusted: true` のようなオプション付きの行を出す。現在の Brewfile は 2026-12-24 に `brew bundle dump`（`update_brewfile.sh` と同じ指定。`brew update` はしていない）で作り直したもので、手で 3 点変えてある: `brew "asdf"` を除いた（実行時ツールは mise で入れる）。`asdf` が入ったままの Mac で `update_brewfile.sh` を実行すると `brew "asdf"` が戻るので、コミット前に差分を確かめる。もう 1 点、信頼していない tap の formula（`idb-companion`・`maestro`・`bun`・`supabase`）は、dump が何も言わずに省くので `trusted: true` 付きで手で足してある（`trusted: true` は、導入する Mac でその formula を信頼する指定）。再生成すると消え、tap の行だけが残るので、`tests/check.zsh` が「tap にはそこから入れる項目がある」で検出する。3 点目は App Store アプリで、日本のストアから無くなった旧版（Keynote `409183694`・Pages `409201541`・Numbers `409203825`・RunCat `1429033973`）を除き、新版（`361285480`・`361309726`・`361304891`）と RunCat Neo（`6757801838`）にした。旧版が入ったままの Mac で再生成すると戻る。
- **Dock** — `files/dock/apps.txt` に 1 行 1 アプリのパスを並び順どおりに書く（Dock 自身は Safari を `/System/Volumes/Preboot/Cryptexes/…` の実体のパスで持つが、ここには `/Applications/Safari.app` と書く）。`system_config.sh` は Dock を全消去してからこの順に追加し、存在しないパスは飛ばす。Dock に追加するフォルダ（`~/Documents/screenshot`）は追加の前に作る（`dockutil` は存在しないパスをフォルダではなくファイルとして追加する）。`dockutil` と `defaultbrowser` は未導入なら一時的に入れ、使用後に削除する。
- **実行時ツール（mise）** — 入れる言語と、Node.js の版をまたいで使うコマンド（pnpm・yarn・ccstatusline）は `files/mise/config.toml` に書く。`npm install -g` で入れたものは、その時の Node.js の版の中にしか入らず、版を上げると使えなくなるので、残したいコマンドはここに足す。yarn だけ `1` 系を指定し（`latest` は 4 系で、以前 `npm install -g yarn` が入れていた 1.22 系とは別系統）、ほかは最新版を指す。`link.sh` がこれを `~/.config/mise/config.toml` へリンクし、`mise.sh` が `mise install` で導入する。`zshrc` は `~/.asdf/shims` があれば asdf を、無ければ mise を有効にする。asdf から移行していない Mac の動作を変えないための分岐で、その Mac で `~/.asdf` を消すと mise に切り替わる。zshrc は mise の導入前（`link.sh` の直後）から読まれるので、mise の行は `command -v mise` で保護している。`mise install` が失敗した場合は、`brew.sh` と同じく続行するかを尋ねる。pnpm と `npm:` で始まるツールは導入時に発行元を検証するため外部と通信し、mise 2026.12.1 の macOS 版ではこの通信ができず導入に失敗した（2026.12.7 では通る。リリースノート上の修正は 2026.12.2）。
- **システム設定の値** — `system_config.sh` の値は、その時点で使っている Mac の設定を写したもの。2026-12-24 に、標準から変えてあるのにスクリプトに無かった設定を `defaults` の読み取りで探し、キー・型・値をその Mac の現在値と照合して足した（外観、ファンクションキー、キーボードナビゲーション、地球儀キー、日本語入力、スクロールの速さ、Magic Mouse の副ボタン、Option + スクロールのズーム、タイルの隙間、Finder の最近使ったタグ、Terminal の既定プロファイル）。AirDrop の受信範囲を「すべての人」にする設定は、受信範囲が広がることを伝えたうえで、ユーザーの指示で足した。`defaults` で設定できないものも同じ日に調べ、開発者モード（`sudo DevToolsSecurity -enable`）を足した。検討して見送ったもの: VS Code の拡張機能を Brewfile に載せること（VS Code のアカウント同期で足りる）、共有の質問をサービスごとに分けること。効くかどうかは実機で適用するまで分からない。`com.apple.universalaccess` への書き込みには、`install.sh` が確かめているフルディスクアクセスが要る。見つかったが足していないもの: macOS アップデートの自動インストール、Spotlight のクリップボード履歴、バッテリー時の低電力モード（方針の判断が要る）、Caps Lock と Control の入れ替え（キーボードごとの番号で保存される）、アクティビティモニタと既定のアプリ（アプリ個別）、Launchpad の並び（今の macOS では効かない可能性）。
- **マシン固有設定** — `config.ini`（gitignore 対象、雛形は `config.ini.example`）を `config.sh` が書き、`system_config.sh` が `read_config` で読む。`[name]` のコンピュータ名・ホスト名は `scutil --set` に渡す。`[options]` の `sharing`（ファイル共有・画面共有・リモートログイン）と `never_sleep`（スリープ・ディスプレイ・ディスクのスリープとスクリーンセーバーの無効化）は、値が `on` のときだけ設定する。`launchctl enable` は存在しない名前でもエラーにならないので、plist の `Label` と同じ名前を書く（リモートログインは `ssh.plist` の中の `com.openssh.sshd`。`6dbbb56` から 2026-12 まで `ssh` と書いていて有効になっていなかった。`tests/check.zsh` が照合する）。`off` のときと `[options]` が無い古い `config.ini` のときは、有効にも無効にもしない。`[options]` の `xcode` は `xcode.sh` が読み、`on` のときだけ Xcode を入れる。
- **リンク対象の列挙** — リンクするファイルは `link.sh` に `link <リポジトリのファイル> <リンク先>` の形で、削除するファイルは `uninstall.sh` に直書きされている（`files/` を走査してはいない）。ドットファイルを追加するときは両方に追記する。`link` 関数（`scripts/lib/backup_link.sh`）は、リンク先に通常のファイルやフォルダがあれば `backup/dotfiles_<日時>/`（gitignore 対象）の下の、ホームと同じ場所関係の位置へ移してからリンクする（`settings.json` のように同じ名前のファイルが上書きし合わないように）。リンク先が既にリンクなら、そのまま張り替える（向き先のファイルには触らない）。
- **vim** — リンクされるのは `vimrc` だけ。`vimrc` は自身のシンボリックリンクを解決し、同じディレクトリの `dein.toml`・`dein_lazy.toml` を参照する（`dein#load_state` のブロック内）。toml は `vimrc` と同じディレクトリに置いておく必要がある。

### `tests/`（テスト）

`tests/confirm_test.zsh` は `scripts/lib/confirm.sh` をパイプ越しに動かして、答えの読み取り・聞き直し・入力が尽きた場合・次の入力に何も残さないことを確かめる。

`tests/brew_skip_test.zsh` は `scripts/lib/brew_skip.sh` を動かして、外された項目だけが 3 行に載ること、App Store アプリが ID で載ること、3 行が環境変数に届くことを確かめる。

`tests/common_test.zsh` は `config.ini.example` を見本にして、`read_config` がキーを完全一致で、自分のセクションの中だけから読むことを確かめる（本物の `config.ini` は読まない）。`use_homebrew` が Homebrew の `bin` を PATH の先頭に入れ、別名やオプションを持ち込まないことも確かめる。

`tests/permissions_test.zsh` は `has_full_disk_access` を、普通のファイルと存在しないパスで確かめる。

`tests/hostname_test.zsh` は `scripts/lib/hostname.sh` の 3 つの関数を、日本語・全角・記号を含む名前で確かめる。

`tests/sections_test.zsh` は `scripts/lib/sections.sh` を、表示するだけの代役のまとまりで確かめる（失敗したまとまりがその場で止まること、次のまとまりが実行されること、失敗の報告）。

`tests/xcode_test.zsh` は `scripts/lib/xcode.sh` の `install_xcode` を、`xcodes`・`sudo`・`read_config`・`confirm` を表示するだけの代役にして確かめる。代役が動いている間は PATH を存在しないフォルダにしているので、代役の無いコマンドは動かない。

`tests/link_scenarios.py` は、`scripts/` と `files/` を一時フォルダに複製し、複製の `link.sh` を `HOME` を別の一時フォルダに向けて動かす。何も無いホーム、通常のファイルとリンクが既にあるホーム、2 回目の実行で、リンクの向き先と退避の内容を確かめる。`init.sh` が使う `link_prezto_runcoms` も、作り物の Prezto フォルダに対して同じ方法で確かめる（`init.sh` 自体は動かさない）。リンクの一覧は複製の `link.sh` から読むので、`link` の行の書き方を変えたらこのテストも合わせて直す。

`tests/run_all.zsh` は、このフォルダの `.zsh` と `.py` のテストを順に全部実行し、1 本 1 行で結果を出す。

`tests/config_scenarios.py` は、`scripts/` と Brewfile を一時フォルダに複製し、複製の `config.sh` を仮の端末（Python の `pty`）で動かす。質問の順番、`y` のあとの Enter が次の質問に流れないこと、選択画面の操作と Ctrl-C、`config.ini` と `.brew_skip` の中身、tap・コメント・オプション付きの Brewfile、壊れた Brewfile、Homebrew が無い場合を確かめる。`/opt/homebrew/bin/brew` が要る（`brew bundle list` を読み取りに使う）。関数のテストが全部通っていても、ここでしか見つからない不具合がある（選択結果の計算の誤りは、これで見つかった）。`config.sh` の質問や画面を変えたら、このテストも合わせて直す。

`tests/check.zsh` は、上の「ファイルをまたぐ結合」と「セットアップフロー」の決まりのうち、ファイルを読むだけで確かめられるものを照合する。git・brew・mise・ネットワークは使わない。以下は `tests/check.zsh` について。

- **確かめる内容** — 構文（`zsh -n`）、`install.sh` の `scripts` 配列と `scripts/*.sh` の対応（存在・実行権限・`set -e`・配列に入っていないスクリプトが無いこと）、ルート直下の 3 スクリプトの実行権限、`link.sh` のリンク元の存在、リンク先と `uninstall.sh` の削除対象の対応、サブフォルダへのリンクより前に `mkdir -p` があること、`config.sh` が `init.sh` より後にあること、Brewfile の `mas` の行の形と項目の重複、tap ごとにそこから入れる項目があり `trusted: true` が付いていること、`config.sh` が `brew bundle list` を使い、どのスクリプトも `brew`・`cask` の行を正規表現で解析していないこと、`mise.sh` が手順にあるなら Brewfile に `brew "mise"` があること、mise の設定の形、`npm:` で始まるツールがあるなら `node` もあること、`messages.sh` の日英のキーと `%s`・`%d` の数、使われているのに未定義のキーと定義されているのに未使用のキー、`apps.txt` の行の形と重複、`config.ini` のキー（読む側・雛形・`config.sh` の書き出し）、`.gitignore` に `config.ini` と選択結果の受け渡しファイル（名前は `common.sh` の `BREW_SKIP_FILE` から読む）があること、vim の toml の配置、`ln` を直接呼ぶのが `backup_link.sh` だけであること、手順のスクリプトが `~/.zshrc` を読まず、Homebrew のコマンドを使う前に `use_homebrew` を呼ぶこと、`install.sh` が `has_full_disk_access` で権限を確かめること、スクリプトが `~/.zprofile` などに追記しないこと、`config.ini` のキーが雛形の同じセクションにあり `config.sh` が書き出すこと、`system_config.sh` が `[options]` を読み、共有とスリープの設定が条件の中にあること、`system_config.sh` の設定がすべて `configure_*` の中にあり、定義したまとまりがすべて `run_section` で実行されること、`defaults write` の行がすべて型を持つこと、`xcode.sh` が手順の最後にあり、Xcode を入れるかどうかを `[options] xcode` で決めること、`init.sh` が Xcode のツールを待ってから `git` を使うこと、`uninstall.sh` が何かを消す前に確認し、App Store アプリを Homebrew より先に消すこと、ホームフォルダの絶対パスを直書きしていないこと、確認の質問が `confirm` を使い `read -q` を使っていないこと、`install.sh` の後始末の trap（EXIT・INT・TERM）が sudoers ファイルを置く行より前にあること、`mise.sh` が `command -v mise` を `mise install` より前に持つこと、この `CLAUDE.md` の手順一覧とリンク先の記載。
- **確かめない内容** — Brewfile や `apps.txt` の中身が実際の Mac と合っているか、`system_config.sh` と `uninstall.sh` が実際に何をするか。
- **解析の前提** — いまの書き方（`link "$ROOT_DIR"/files/… ~/…` の 1 行、`rm -rf` の継続行、`_MSG[キー]=` の 1 行代入、`read_config "name" "キー"`、`confirm "…"` の呼び出し、行頭からの `trap … EXIT`・`INT`・`TERM`、`sudo install … "$SUDOERS_TMP"`、`common.sh` の `BREW_SKIP_FILE="$ROOT_DIR/…"`、`system_config.sh` の行頭からの `configure_名前() {` と `run_section "名前" configure_名前`（共有とスリープのコマンドは、まとまりの中の `if` の中なので字下げが 4 文字以上）、この `CLAUDE.md` の番号付きの手順一覧）を前提に読み取る。書き方を変えると「読み取れる」のチェックが FAIL になるので、チェック側も合わせて直す。
- **引数** — リポジトリのルートを渡せる（省略時はスクリプト自身の位置から求める）。`git archive` で書き出したコミット済みの内容を確かめるときに使う。
- **チェックを足すとき** — ファイルをまたぐ決まりを新しく作ったら、ここにもチェックを足す。足したチェックは、複製をわざと壊して FAIL になることを確かめる（導入時、行の形のチェック 3 つが正規表現の誤りを `2>/dev/null` で隠して常に通過していたのを、この方法で見つけた）。一覧を走査するチェックは、一覧が空だと何も見ずに通過するので、一覧ごとに「読み取れる」のチェックを置いている。

### 稼働中の環境との関係

セットアップ済みの Mac では `~/.zshrc`・`~/.zpreztorc`・`~/.vimrc`・`~/.tmux.conf`・`~/.gitconfig`・`~/.gitignore`・`~/.config/mise/config.toml`・`~/.config/cmux/cmux.json`・`~/.config/zed/settings.json`・`~/.config/ccstatusline/settings.json` がこのリポジトリの `files/` を指している。最後の 3 つはアプリの設定画面からも書き換わる。アプリがファイルを置き換える方式で保存すると、リンクが通常のファイルに戻り、以後の変更がリポジトリに入らなくなる（そうなるかは確かめていない）。その場合は内容を `files/` に写してから `link.sh` で張り直す。`~/.zprofile`・`~/.zshenv`・`~/.zlogin`・`~/.zlogout` は Prezto の取得物を指している（2026-12-24 より前にセットアップした Mac では、その `runcoms/zprofile` に以前の `init.sh` が追記した `brew shellenv` の行が残っている。Docker Desktop など他のアプリが追記した行も同じ場所に入る）。

- この 10 ファイル（と `vimrc` 経由で読まれる dein の toml）は、編集して保存した時点でその Mac の設定が変わる。mise の設定は、保存した時点で mise が使う版の解決に効く（ツールを書き足すと、その Mac では導入するまで未導入の扱いになる）。`files/brew/Brewfile` と `files/dock/apps.txt` はスクリプト実行時に読まれるだけ。
- `files/git/gitignore` は全リポジトリに効くグローバル excludes、`files/git/gitconfig` は 1Password の `op-ssh-sign` による SSH 署名（`commit.gpgsign = true`）を有効にしている。
- 逆に、`~/.zshrc` への追記はシンボリックリンク越しに `files/zsh/zshrc` へ書き込まれ、コミットするまで未コミット差分として残る。

## 経緯

`git log` から読み取れる事実だけを書く（理由はコミットメッセージに無いので推測していない）。

- **2019-03** — `vimrc`・`dein.toml`・`dein_lazy.toml`・`tmux.conf`・`vim_cheatseet.md` と、`ln -s` 2 行の `install.sh` だけのドットファイル置き場。
- **2023-06-20**（`eb5923b`）— セットアップスクリプトが初めて入ったコミット。`Makefile` と `bin/*.sh`（init・link・brew・asdf・npm・system_config・uninstall・update_brewfile）、Brewfile、`zshrc` を追加し、旧 `install.sh` と `vim_cheatseet.md` を削除。当時のスクリプトは `sh`。
- **2023-12** — シェバンを `sh` から zsh に変更（`c65a38c`・`c9db7eb`・`ccfefcc`）、`zshrc` の PATH に `/opt/homebrew/bin` を追加（`9e6daab`）、`init.sh` に `brew shellenv` を追加（`ccfefcc`）、Rosetta 2 を追加（`1bab9cd`）、`init.sh` を再実行できる形に（`c6ad5aa`）。
- **2024-04〜05** — 設定ファイルを `files/` に集約（`bced4f1`）、`config.ini` を導入（`c33ad67`・`8b92465`）、`Makefile` を廃してセットアップ手順の呼び出しを `install.sh` の `scripts` 配列に置き換え（`89af89f`）、`set -e`（`cf01078`）、対話式の `config.sh`、sudo keep-alive・`caffeinate`・再起動確認を追加。
- **2025-05**（`d3c9ca9`）— `asdf global` を `asdf set --home` に置換し、golang を追加。
- **2026-02** — `CLAUDE.md`（`2f30bb4`）、パッケージ選択 UI（`0442b40`）、`lib/common.sh`（`b6ebec1`）、`bin/` → `scripts/`（`8a82892`）、`files/<ツール>/` への再編（`9b440b2`）、日英メッセージ（`263679f`）、一時 NOPASSWD（`9c89464`）、`files/dock/apps.txt`（`6564a34`）、フルディスクアクセスの自動判定（`59551f3`）。
- **2026-12** — 実行時ツールの導入を asdf から mise に置き換え（`a9d9760`。`scripts/asdf.sh` を削除し `scripts/mise.sh` と `files/mise/config.toml` を追加）。導入対象に Java と Rust が加わった。続けて `scripts/node.sh` を削除して pnpm・yarn を mise の設定に移し、ccstatusline を足した。整合性チェック `tests/check.zsh` を追加した（このリポジトリで初めてのテスト、`0919c15`）。確認の質問を `read -q` から 1 行読みの `confirm` に替え、中断時の後始末、sudoers の期限、道具が無い場合の扱いを直した（`4dba2f5`）。`init.sh` を `config.sh` の前に移し、パッケージ選択を `brew bundle list` と `HOMEBREW_BUNDLE_*_SKIP` に置き換えた（`9c9a8fb`）。`uninstall.sh` に確認を足して削除の順番を直し、共有機能とスリープ無効を `config.ini` の選択制にし、`init.sh` に Xcode のツールの待機を足した。`zshrc` の重複行（ホームの絶対パス入り）と、削除済みのファイルを指していた `dein.toml` の vim-cheatsheet を外し、`.claude/settings.local.json` の追跡をやめた（`c475e3c`・`673fbe9`）。Brewfile と Dock の一覧をその時点の Mac の内容で作り直した（`83d52ee`・`1abba19`）。`link.sh` に既存ファイルの退避を足し、ホスト名を保存前に確かめるようにし、`init.sh` から `~/.zprofile` への追記をやめた（`eeba8a6`）。`system_config.sh` を 12 個のまとまりに分け、1 つが失敗しても後ろが実行されるようにした（`5302317`）。その Mac で標準から変えてあった設定 23 行を足し、まとまりは 17 個になった（`d016946`）。続けて AirDrop の設定（`03c5b8f`）と開発者モード（`e2da818`）を足した。Xcode 本体を `xcodes` で入れる手順 `scripts/xcode.sh` を、選択制で最後に足した（`37ccb28`）。全体を見直して、Prezto のリンクの退避、App Store へのサインインの案内、フルディスクアクセスの判定、手順が `~/.zshrc` を読まないことを直した。

一度採用して取り下げた方式（同じ案を出し直さないための記録）:

- `Makefile` のステップ別ターゲット — `eb5923b` で導入、`89af89f` で `install.sh` に置き換え。
- root パスワードを `config.ini` に保存して `sudo -S` に流す方式 — `68a684d` で導入、同日 `89af89f` で撤回。現在は keep-alive と任意の一時 NOPASSWD。
- `defaults write com.apple.finder FXICloudDrive*` による iCloud 同期の有効化 — `08ec217` で導入、同日 `9fd6981` で削除。現在は手動確認。
- App Management 権限の確認 — `15d24cd`・`24e40f3`。`1f26e34` でフルディスクアクセスの確認に置き換え。
- `defaultbrowser` をソースから `make install` — `eb5923b`。`3cc5cc3` で一時的な `brew install` に。
- Dock のアプリ一覧をスクリプト内の配列に直書き — `4e7f399`。`6564a34` で `files/dock/apps.txt` に分離。
- `gitconfig` の include と `vimrc` の toml パスにあった `~/dotfiles` 固定 — `5a5745d` で除去。
- `Brewfile.lock.json` の追跡 — `0d0dadf` で追加、`9b440b2` で削除（gitignore は `b6ebec1`）。
- asdf のバージョン固定 — `c07f69e`（flutter）と `d1a3cd0`（nodejs）で `asdf latest` に。
- asdf による実行時ツールの導入（`scripts/asdf.sh`、対象は Node.js・Flutter・Golang）— `eb5923b` で導入、2026-12 に mise（`scripts/mise.sh` と `files/mise/config.toml`）へ置き換え（`a9d9760`）。
- Brewfile の正規表現による解析と、選ばれた行だけを書き出した `.brewfile_selected` — `0442b40` で導入、2026-12 に `brew bundle list` と飛ばす指定（`.brew_skip`）へ置き換え。オプション付きの行を選ぶと `config.sh` が異常終了し、tap の行が抜け落ちたため。これに伴い、`config.sh` を最初に動かす順番（質問を最初にまとめる）もやめた。
- `update_brewfile.sh` の `brew leaves` による絞り込み — `e64c6b6` で導入、2026-12 に削除。`brew bundle dump` は明示的に入れた formula しか出さないので、消えていたのは依存ではなく、ほかの formula からも依存されている明示的な導入分だった。
- 共有機能（ファイル共有・画面共有・リモートログイン）の有効化とスリープの無効化を、どの Mac にも無条件で設定する方式 — 2026-12 に `config.ini` の `[options]` で選ぶ方式へ変更（共有機能を `launchctl enable` で有効にする書き方は `6dbbb56` から）。
- 確認なしで始まる `uninstall.sh` — 2026-12 に、最初に確認を取る形へ変更。あわせて、`mas` を消したあとに `mas uninstall` を root なしで呼んでいた順番を直した。
- Xcode 本体をセットアップの対象外にして、あとから手作業で入れる方式 — App Store 版（`mas "Xcode"`）を `7b66628` で Brewfile から外して以来そうなっていた。2026-12 に、`xcodes` で入れる手順を選択制で追加。あわせて、Xcode が無い時点で実行されて何もしていなかった `brew.sh` の `sudo xcodebuild -license accept` を、Xcode の導入のあとへ移した。
- 各手順の冒頭で `source ~/.zshrc || true` として PATH を得る方式 — 2026-12 に `use_homebrew` へ変更（`uninstall.sh` を除く）。
- Time Machine の設定ファイルだけでフルディスクアクセスを判定する方式 — `59551f3` で導入、2026-12 に、どちらかを開ければよい 2 つのファイルでの判定へ変更。
- `system_config.sh` の設定を 1 本の流れとして `set -e` の下で順に実行する方式 — 2026-12 に、まとまりごとに独立して実行する方式へ変更。1 つの失敗（たとえば Dock 用の道具の導入）で、それより後ろの設定が全部入らなくなるため。
- `ln -sf` で既存のファイルを退避せずに置き換える `link.sh` — 2026-12 に、通常のファイルを `backup/` へ移してからリンクする `link` 関数へ変更。
- `init.sh` から `~/.zprofile` への `brew shellenv` の追記 — `ccfefcc` で導入、2026-12 に削除。追記先の実体が Prezto の取得物で、その作業ツリーを書き換えていたうえ、Prezto の PATH 設定のあとでは何も出力していなかった。リポジトリに `zprofile` を持って張り替える案も試したが、同じ結果になるだけなので採らなかった。
- コンピュータ名から作ったホスト名を確かめずに保存する方式 — 2026-12 に、英数字とハイフン以外を捨てた初期値と、保存前の検証へ変更。
- `npm install -g` による yarn・pnpm の導入（`scripts/node.sh`）— `eb5923b` で `bin/npm.sh` として導入（当時は yarn のみ）、`c13d7d9` で `node.sh` に改名、2026-12 に mise の設定へ移して削除。

README の「自動化できなかったもの」節にあった「Status Menu の表示設定」は、`8c5bb96` で自動化され、`1f26e34` で節から外れた。

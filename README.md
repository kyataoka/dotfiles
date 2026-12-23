# dotfiles

macOS（Apple Silicon）の環境を復元するための、ドットファイルとセットアップスクリプトです。

# How to use

```
$ git clone https://github.com/kyataoka/dotfiles.git
$ cd dotfiles
$ ./install.sh
```

## 実行の前に

- 新しい Mac で `git` を初めて使うと、Xcode Command Line Tools のインストールを求められます。済ませてから clone してください。
- ホームに既にある `.zshrc` や `.gitconfig` などは、リポジトリのファイルへのリンクに置き換わります。元のファイルは `backup/` に退避されます。
- App Store アプリも入れる場合は、先に App Store にサインインしておきます。サインインしていないと、App Store アプリの導入だけが失敗します。
- Terminal にフルディスクアクセスが要ります。無い場合は `install.sh` が設定画面を開いて終了するので、追加して Terminal を再起動してから、もう一度実行してください。
- Documents と Desktop の iCloud 同期は、手動で有効にしておきます（下の「自動化できなかったもの」）。

## 実行すると

質問には `y` か `n` を入力して Enter で答えます。

1. iCloud 同期を済ませたか、セットアップ中のパスワード入力を省略するかを尋ねます。
2. Xcode Command Line Tools・Rosetta 2・Prezto・Homebrew を入れます。
3. コンピュータ名とホスト名、共有機能（ファイル共有・画面共有・リモートログイン）を有効にするか、スリープを無効にするか、Xcode を入れるかを尋ねます。
4. インストールするパッケージを選ぶかを尋ねます。選ばなければ Brewfile の全部を入れます。
5. ドットファイルのリンク、Homebrew のパッケージ、mise のランタイム、macOS のシステム設定の順に進みます。
6. Xcode を入れると答えた場合は、最後に [xcodes](https://github.com/XcodesOrg/xcodes) で最新の Xcode を入れます。ここで Apple ID・パスワード・確認コードを入力します。
7. 再起動するかを尋ねます。

同じ環境を復元するときは全部を入れ、別の構成にしたい Mac では 3 と 4 で選び分けます。

# そのほかのコマンド

```
$ ./update_brewfile.sh   # この Mac の Homebrew の内容で files/brew/Brewfile を作り直す
$ ./uninstall.sh         # パッケージ・Homebrew・ドットファイルなどを削除する（最初に確認があります）
```

`uninstall.sh` は、`install.sh` が変えたシステム設定を元に戻しません。

# テスト

```
$ zsh tests/run_all.zsh
```

Mac の設定を変えず、何もインストールしません。`tests/` の中のテストを全部実行します（数分かかります）。`scripts/config.sh` と `scripts/link.sh` は、複製を一時フォルダで動かして確かめます。

# 自動化できなかったもの

- Documents と Desktop の iCloud 同期

# 将来の展望

- MDM（モバイルデバイス管理）を導入し、TCC権限（フルディスクアクセス等）の事前承認を自動化する

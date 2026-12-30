# 共通変数定義
# 各スクリプトから source して利用する
# zsh では source 時に $0 が source 先のパスになるため、
# このファイルの位置から ROOT_DIR を算出する

ROOT_DIR="$(cd "$(dirname "$0")"/../.. && pwd)"
CONFIG_FILE="$ROOT_DIR/config.ini"
BREWFILE="$ROOT_DIR/files/brew/Brewfile"
# パッケージ選択で外された項目（config.sh が書き、brew.sh が読んで削除する）
BREW_SKIP_FILE="$ROOT_DIR/.brew_skip"
# Xcode が入るまで待たせている formula（brew.sh が書き、xcode.sh が入れて削除する）
BREW_AFTER_XCODE_FILE="$ROOT_DIR/.brew_after_xcode"
# link.sh が zshrc を張る前（PATH が通る前）に動く config.sh からも呼べるよう、絶対パスで持つ
BREW_BIN="/opt/homebrew/bin/brew"

# Homebrew のコマンド（brew と、brew で入れた mise・xcodes など）を PATH に入れる
# 手順のスクリプトは ~/.zshrc を読まない。~/.zshrc は対話用の設定で、読むと数百の別名（rm -i など）や
# noclobber などのオプションがスクリプトに付き、何かが追記されるたびに中身が変わるため
use_homebrew() {
  if [[ -x "$BREW_BIN" ]]; then
    eval "$("$BREW_BIN" shellenv)"
  fi
}

# config.ini から値を読み取る
# 使用例: read_config "name" "computer_name"
# キーは完全一致で、指定したセクションの中だけを探す。見つからなければ何も出力しない
read_config() {
  local section="$1" key="$2"
  awk -F ' = ' -v section="[$section]" -v key="$key" '
    /^\[/ { in_section = ($0 == section); next }
    in_section && $1 == key { sub(/^[^=]* = /, ""); print; exit }
  ' "$CONFIG_FILE"
}

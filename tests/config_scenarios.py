#!/usr/bin/env python3
"""Scenario tests for scripts/config.sh, driven through a pseudo terminal.

The questions, the package selection screen and Ctrl-C only behave like the real thing on
a terminal, so this test types into one. It never runs the repository's own scripts in
place: scripts/ and the Brewfile are copied into a temporary folder and the copy's
config.sh is run there. config.sh writes only inside its own repository root, so the real
config.ini and .brew_skip are never touched, and the temporary folder is removed at the end.

The copy runs with PATH=/usr/bin:/bin and HOME set to the temporary folder. The only
Homebrew command config.sh calls is `brew bundle list`, which reads the Brewfile and
installs nothing.

Usage: python3 tests/config_scenarios.py [repository root]
Needs: Homebrew at /opt/homebrew.
"""

import fcntl
import os
import pty
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import termios
import time

ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BREW = "/opt/homebrew/bin/brew"
DOWN = "\x1b[B"
CTRL_C = "\x03"

# What each question or screen looks like, in Japanese or English.
PATTERNS = {
    "overwrite": r"上書きしますか|overwrite it",
    "name": r"コンピュータ名を入力|Enter computer_name",
    "host": r"(?<!ローカル)ホスト名を入力 \(|Enter hostname",
    "host_mac": r"(?<!ローカル)ホスト名を入力 \(デフォルト: mac\)|Enter hostname \(default: mac\)",
    "bad_host": r"(?<!ローカル)ホスト名に使えるのは|A host name may only",
    "bad_local": r"ローカルホスト名に使えるのは|A local host name may only",
    "local": r"ローカルホスト名を入力|Enter local_hostname",
    "sharing": r"リモートログインを有効にしますか|remote login\?",
    "sleep": r"スリープを無効にしますか|Turn off sleep",
    "xcode": r"Xcodeをインストールしますか|install Xcode\?",
    "save": r"保存しますか|save the new configuration",
    "mas_notice": r"App Storeにサインイン|signed in to the App Store",
    "select": r"選択しますか|select packages",
    "all": r"全パッケージ|Installing all packages",
    "hint": r"y か n|type y or n",
    "done": r"選択完了|selection complete",
    "bye": r"終了します|Exiting",
    "missing": r"Homebrewが見つからない|Homebrew was not found",
    "unreadable": r"Brewfileを読み取れません|Could not read the Brewfile",
    "page1": r"\[1/3\]",
    "page2": r"\[2/3\]",
    "page3": r"\[3/3\]",
}

INI = (
    "[name]\ncomputer_name = Test Mac\nhostname = test-mac\nlocal_hostname = test-mac\n"
    "\n[options]\nsharing = on\nnever_sleep = off\nxcode = on\n"
)

passed = 0
failed = 0


def note(ok, label, detail=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"  ok   {label}", flush=True)
    else:
        failed += 1
        print(f"  FAIL {label}", flush=True)
        if detail:
            print(f"         {detail}", flush=True)
    return ok


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        return None


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


class Copy:
    """A private copy of the parts of the repository that config.sh reads."""

    def __init__(self, parent, name, config=None):
        self.root = os.path.join(parent, name)
        self.home = os.path.join(parent, name + "-home")
        os.makedirs(os.path.join(self.root, "files", "brew"))
        os.makedirs(self.home)
        shutil.copytree(os.path.join(ROOT, "scripts"), os.path.join(self.root, "scripts"))
        shutil.copy(os.path.join(ROOT, "files", "brew", "Brewfile"), self.brewfile)
        if config is not None:
            write(self.config, config)

    @property
    def brewfile(self):
        return os.path.join(self.root, "files", "brew", "Brewfile")

    @property
    def config(self):
        return os.path.join(self.root, "config.ini")

    @property
    def skip(self):
        return os.path.join(self.root, ".brew_skip")


class Terminal:
    """config.sh of a copy, running on a pseudo terminal."""

    def __init__(self, copy):
        self.out = b""
        self.pos = 0
        self.status = None
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            env = {"PATH": "/usr/bin:/bin", "HOME": copy.home, "TERM": "xterm-256color", "LANG": "ja_JP.UTF-8"}
            os.execve("/bin/zsh", ["/bin/zsh", os.path.join(copy.root, "scripts", "config.sh")], env)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 120, 0, 0))

    def pump(self, seconds):
        end = time.time() + seconds
        while time.time() < end:
            ready, _, _ = select.select([self.fd], [], [], 0.05)
            if ready:
                try:
                    data = os.read(self.fd, 65536)
                except OSError:
                    return
                if not data:
                    return
                self.out += data

    def text(self, start=0):
        return self.out[start:].decode(errors="replace")

    def expect(self, key, label, timeout=30.0):
        """Wait until the pattern shows up after everything matched so far."""
        end = time.time() + timeout
        while time.time() < end:
            match = re.search(PATTERNS[key], self.text(self.pos))
            if match:
                self.pos += len(self.text(self.pos)[: match.end()].encode())
                return note(True, label)
            self.pump(0.1)
        return note(False, label, "出てこなかった")

    def shows(self, label, *texts, timeout=10.0):
        """Wait until every text has been printed. The screen is drawn in pieces, so a text
        that belongs to it may arrive a moment after its header."""
        end = time.time() + timeout
        while time.time() < end:
            if all(text in self.text() for text in texts):
                return note(True, label)
            self.pump(0.1)
        return note(False, label, "出てこなかった")

    def absent(self, key, label, wait=1.0):
        """The pattern must not show up on its own: the script has to be waiting for an answer."""
        self.pump(wait)
        return note(re.search(PATTERNS[key], self.text(self.pos)) is None, label)

    def send(self, *keys):
        for key in keys:
            try:
                os.write(self.fd, key.encode())
            except OSError:
                note(False, "入力を送る", "スクリプトが既に終了していた")
                return
            self.pump(0.2)

    def finish(self, label, expected, timeout=8.0):
        end = time.time() + timeout
        while time.time() < end and self.status is None:
            self.pump(0.1)
            pid, status = os.waitpid(self.pid, os.WNOHANG)
            if pid:
                self.status = os.waitstatus_to_exitcode(status)
        if self.status is None:
            try:
                os.killpg(self.pid, signal.SIGKILL)
            except OSError:
                pass
            os.waitpid(self.pid, 0)
        got = "終了しない" if self.status is None else self.status
        note(got == expected, f"{label}（終了コード {expected}）", f"実際: {got}")


def brew_names(kind, brewfile):
    env = dict(os.environ, HOMEBREW_NO_AUTO_UPDATE="1")
    result = subprocess.run([BREW, "bundle", "list", kind, f"--file={brewfile}"], capture_output=True, text=True, env=env)
    return result.stdout.splitlines()


def to_selection(copy):
    """Start with an existing config.ini, keep it, and stop at the selection question."""
    term = Terminal(copy)
    term.expect("overwrite", "上書きの質問が出る")
    term.send("n\r")
    term.expect("select", "パッケージ選択の質問が出る")
    return term


def scenarios(tmp):
    brewfile = read(os.path.join(ROOT, "files", "brew", "Brewfile"))
    formulae = brew_names("--formula", os.path.join(ROOT, "files", "brew", "Brewfile"))
    casks = brew_names("--cask", os.path.join(ROOT, "files", "brew", "Brewfile"))
    apps = re.findall(r'^mas "(.+)", id: ([0-9]+)', brewfile, re.M)
    total = len(formulae) + len(casks) + len(apps)
    print(f"Brewfile: CLI ツール {len(formulae)} / アプリ {len(casks)} / App Store {len(apps)}", flush=True)

    print("\n[設定ファイルが無い Mac]", flush=True)
    copy = Copy(tmp, "fresh")
    term = Terminal(copy)
    term.expect("name", "コンピュータ名の質問が出る")
    term.send("\r")
    term.expect("name", "空のまま Enter を押すと、もう一度聞く")
    term.send("Test Mac\r")
    term.expect("host", "ホスト名の質問が出る")
    term.send("my mac\r")
    term.expect("bad_host", "空白入りのホスト名には案内が出る")
    term.expect("host", "ホスト名をもう一度聞く")
    term.send("\r")
    term.expect("local", "ローカルホスト名の質問が出る")
    term.send("test.mac\r")
    term.expect("bad_local", "ピリオド入りのローカルホスト名には案内が出る")
    term.expect("local", "ローカルホスト名をもう一度聞く")
    term.send("\r")
    term.expect("sharing", "共有の質問が出る")
    term.send("y", "\r")
    term.expect("sleep", "y のあとに Enter を押しても、スリープの質問は答えを待つ")
    term.absent("xcode", "スリープの質問が勝手に進まない")
    term.send("n\r")
    term.expect("xcode", "Xcode の質問が出る")
    term.send("y\r")
    term.expect("save", "保存の質問が出る")
    term.send("y", "\r")
    term.expect("mas_notice", "App Store へのサインインが要るという案内が出る")
    term.expect("select", "パッケージ選択の質問が出る")
    term.absent("all", "選択の質問が勝手に「いいえ」にならない")
    term.send("n\r")
    term.expect("all", "「いいえ」で全パッケージの案内が出る")
    term.finish("正常に終わる", 0)
    note(read(copy.config) == INI, "config.ini が入力どおりに書かれる", repr(read(copy.config)))
    note(read(copy.skip) is None, ".brew_skip は作られない")

    print("\n[日本語のコンピュータ名]", flush=True)
    copy = Copy(tmp, "japanese")
    term = Terminal(copy)
    term.expect("name", "コンピュータ名の質問が出る")
    term.send("書斎のMac\r")
    term.expect("host_mac", "ホスト名の質問が、英数字の部分だけの初期値（mac）で出る")
    term.send("\r")
    term.expect("local", "ローカルホスト名の質問が出る")
    term.send("書斎\r")
    term.expect("bad_local", "日本語のローカルホスト名には案内が出る")
    term.expect("local", "ローカルホスト名をもう一度聞く")
    term.send("\r")
    term.expect("sharing", "共有の質問が出る")
    term.send("n\r")
    term.expect("sleep", "スリープの質問が出る")
    term.send("n\r")
    term.expect("xcode", "Xcode の質問が出る")
    term.send("n\r")
    term.expect("save", "保存の質問が出る")
    term.send("y\r")
    term.expect("select", "パッケージ選択の質問が出る")
    term.send("n\r")
    term.finish("正常に終わる", 0)
    expected = "[name]\ncomputer_name = 書斎のMac\nhostname = mac\nlocal_hostname = mac\n\n[options]\nsharing = off\nnever_sleep = off\nxcode = off\n"
    note(read(copy.config) == expected, "コンピュータ名は日本語のまま、ホスト名は英数字で保存される", repr(read(copy.config)))

    print("\n[設定ファイルがある Mac で、上書きを途中でやめる]", flush=True)
    copy = Copy(tmp, "overwrite", INI)
    term = Terminal(copy)
    term.expect("overwrite", "上書きの質問が出る")
    term.send("y", "\r")
    term.expect("name", "y のあとに Enter を押しても、コンピュータ名は答えを待つ")
    term.absent("host", "コンピュータ名が空のまま進まない")
    term.send("Second\r")
    term.expect("host", "ホスト名の質問が出る")
    term.send("\r")
    term.expect("local", "ローカルホスト名の質問が出る")
    term.send("\r")
    term.expect("sharing", "共有の質問が出る")
    term.send("n\r")
    term.expect("sleep", "スリープの質問が出る")
    term.send("n\r")
    term.expect("xcode", "Xcode の質問が出る")
    term.send("n\r")
    term.expect("save", "保存の質問が出る")
    term.send("n\r")
    term.expect("bye", "「いいえ」で終了の案内が出る")
    term.finish("中止として終わる", 1)
    note(read(copy.config) == INI, "config.ini は元のまま")

    print("\n[全部選んで確定する]", flush=True)
    copy = Copy(tmp, "all", INI)
    term = to_selection(copy)
    term.send("x\r")
    term.expect("hint", "y / n 以外には案内が出る")
    term.expect("select", "同じ質問をもう一度聞く")
    term.send("y", "\r")
    term.expect("page1", "1 ページ目が出る")
    term.absent("page2", "y のあとの Enter で 1 ページ目が確定しない")
    term.send("\r")
    term.expect("page2", "Enter で 2 ページ目へ進む")
    term.send("\r")
    term.expect("page3", "Enter で 3 ページ目へ進む")
    term.send("\r")
    term.expect("done", "選択完了の案内が出る")
    term.finish("正常に終わる", 0)
    note(read(copy.skip) == "brew \ncask \nmas \n", "飛ばす項目は空になる", repr(read(copy.skip)))
    note(re.search(rf"\b{total}\b", term.text(max(term.pos - 60, 0))) is not None, f"選んだ件数が {total} 件と表示される")
    note(read(copy.brewfile) == brewfile, "Brewfile は書き換えられない")

    print("\n[各ページで 1 件ずつ外す]", flush=True)
    copy = Copy(tmp, "some", INI)
    term = to_selection(copy)
    term.send("y\r")
    term.expect("page1", "1 ページ目が出る")
    term.send(" ", "\r")
    term.expect("page2", "2 ページ目が出る")
    term.send(DOWN, " ", "\r")
    term.expect("page3", "3 ページ目が出る")
    term.send(" ", "\r")
    term.expect("done", "選択完了の案内が出る")
    term.finish("正常に終わる", 0)
    expected = f"brew {formulae[0]}\ncask {casks[1]}\nmas {apps[0][1]}\n"
    note(read(copy.skip) == expected, "外した 3 件だけが飛ばす項目になる（App Store は ID）", f"期待 {expected!r} / 実際 {read(copy.skip)!r}")

    print("\n[選択画面の途中で Ctrl-C]", flush=True)
    copy = Copy(tmp, "interrupt", INI)
    term = to_selection(copy)
    term.send("ｙ\r")
    term.expect("page1", "全角の ｙ でも 1 ページ目が出る")
    term.send("\r")
    term.expect("page2", "2 ページ目が出る")
    term.send(CTRL_C)
    term.finish("その場で終わる", 130)
    note(read(copy.skip) is None, ".brew_skip は作られない")

    print("\n[前回の選択結果が残っていて、今回は選択しない]", flush=True)
    copy = Copy(tmp, "stale", INI)
    write(copy.skip, "brew left-over\ncask \nmas \n")
    term = to_selection(copy)
    term.send("n\r")
    term.expect("all", "全パッケージの案内が出る")
    term.finish("正常に終わる", 0)
    note(read(copy.skip) is None, "前回の .brew_skip が消える")

    print("\n[tap・コメント・オプション付きの Brewfile]", flush=True)
    rich = (
        'tap "oven-sh/bun"\n'
        "# Console Bonsai is a bonsai tree generator\n"
        'brew "cbonsai"\n'
        "# Sync Xcode build configurations\n"
        'brew "artemnovichkov/tap/hinge", trusted: true\n'
        'cask "alfred"\n'
        'cask "saffsanity/sill/sill", trusted: true\n'
        'mas "1Password for Safari", id: 1569813296\n'
        'mas "Keynote", id: 409183694\n'
    )
    copy = Copy(tmp, "rich", INI)
    write(copy.brewfile, rich)
    term = to_selection(copy)
    term.send("y\r")
    term.expect("page1", "1 ページ目が出る")
    term.shows("tap 付き・オプション付きの項目も一覧に出る", "artemnovichkov/tap/hinge", "cbonsai")
    term.send(DOWN, " ", "\r")
    term.expect("page2", "2 ページ目が出る")
    term.send(DOWN, " ", "\r")
    term.expect("page3", "3 ページ目が出る")
    term.shows("空白入りのアプリ名が一覧に出る", "1Password for Safari")
    term.send(" ", "\r")
    term.expect("done", "選択完了の案内が出る")
    term.finish("正常に終わる", 0)
    expected = "brew artemnovichkov/tap/hinge\ncask sill\nmas 1569813296\n"
    note(read(copy.skip) == expected, "オプション付きの項目と空白入りのアプリを外せる", f"期待 {expected!r} / 実際 {read(copy.skip)!r}")
    note(read(copy.brewfile) == rich, "Brewfile は書き換えられない")

    print("\n[同じ名前の App Store アプリが 2 つある Brewfile]", flush=True)
    same_names = (
        'brew "cbonsai"\n'
        'mas "Keynote", id: 409183694\n'
        'mas "Pages", id: 409201541\n'
        'mas "Pages", id: 361309726\n'
    )
    copy = Copy(tmp, "same-names", INI)
    write(copy.brewfile, same_names)
    term = to_selection(copy)
    term.send("y\r")
    term.expect("page1", "1 ページ目が出る")
    term.send("\r")
    term.expect("page3", "アプリが無いので 3 ページ目へ進む")
    term.shows("2 つ目は ID 付きで表示され、見分けられる", "Pages (361309726)")
    term.send(DOWN, DOWN, " ", "\r")
    term.expect("done", "選択完了の案内が出る")
    term.finish("正常に終わる", 0)
    expected = "brew \ncask \nmas 361309726\n"
    note(read(copy.skip) == expected, "外した 1 つだけが飛ばす項目になる（同じ名前のもう 1 つは残る）", f"期待 {expected!r} / 実際 {read(copy.skip)!r}")

    print("\n[壊れた Brewfile]", flush=True)
    copy = Copy(tmp, "broken", INI)
    write(copy.brewfile, 'brew "cbonsai\n')
    term = to_selection(copy)
    term.send("y\r")
    term.expect("unreadable", "読み取れない旨の案内が出る")
    term.finish("失敗として終わる", 1)
    note(read(copy.skip) is None, ".brew_skip は作られない")

    print("\n[Homebrew が無い（複製の common.sh を書き換えて再現）]", flush=True)
    copy = Copy(tmp, "nobrew", INI)
    common = os.path.join(copy.root, "scripts", "lib", "common.sh")
    text = read(common)
    if not note(f'BREW_BIN="{BREW}"' in text, "common.sh の BREW_BIN を見つけられる"):
        return
    write(common, text.replace(f'BREW_BIN="{BREW}"', 'BREW_BIN="/opt/homebrew/bin/no-such-brew"'))
    write(copy.skip, "brew left-over\ncask \nmas \n")
    term = Terminal(copy)
    term.expect("overwrite", "上書きの質問が出る")
    term.send("n\r")
    term.expect("missing", "Homebrew が無い旨の案内が出る")
    term.absent("select", "選択の質問は出ない")
    term.finish("正常に終わる", 0)
    note(read(copy.skip) is None, "前回の .brew_skip が消える")


def main():
    if not os.access(BREW, os.X_OK):
        print(f"{BREW} が無いので実行できません（選択画面は Homebrew に Brewfile を読ませます）")
        return 2
    with tempfile.TemporaryDirectory(prefix="dotfiles-config-scenarios-") as tmp:
        scenarios(tmp)
    print(f"\n結果: ok {passed} / FAIL {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

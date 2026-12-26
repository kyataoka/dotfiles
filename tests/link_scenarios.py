#!/usr/bin/env python3
"""Scenario tests for scripts/link.sh, run against a home folder that is not yours.

link.sh replaces files in the home folder with links, so it is never run in place.
scripts/ and files/ are copied into a temporary folder and the copy's link.sh is run
there with HOME pointing at another temporary folder. Everything it writes, including
the backups of the files it replaces, stays inside those folders, which are removed at
the end. PATH is /usr/bin:/bin; nothing is installed.

The links init.sh makes for Prezto are tested the same way, by calling the library
function it uses (link_prezto_runcoms) against a made-up Prezto folder; init.sh itself,
which installs things, is not run.

Usage: python3 tests/link_scenarios.py [repository root]
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PREZTO_RUNCOMS = ["zlogin", "zlogout", "zpreztorc", "zprofile", "zshenv", "zshrc"]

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
    except (FileNotFoundError, NotADirectoryError):
        return None


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


class Sandbox:
    """A copy of the repository parts link.sh uses, and an empty home folder."""

    def __init__(self, parent, name):
        self.repo = os.path.join(parent, name, "repo")
        self.home = os.path.join(parent, name, "home")
        self.elsewhere = os.path.join(parent, name, "elsewhere")
        os.makedirs(self.home)
        os.makedirs(self.elsewhere)
        shutil.copytree(os.path.join(ROOT, "scripts"), os.path.join(self.repo, "scripts"))
        shutil.copytree(os.path.join(ROOT, "files"), os.path.join(self.repo, "files"))
        # "<destination under the home folder>" -> "<source under files/>", read from link.sh itself.
        text = read(os.path.join(self.repo, "scripts", "link.sh")) or ""
        self.links = {dst: src for src, dst in re.findall(r'^link "\$ROOT_DIR"/(files/\S+) ~/(\S+)$', text, re.M)}

    def run(self):
        env = {"PATH": "/usr/bin:/bin", "HOME": self.home, "LANG": "ja_JP.UTF-8"}
        return subprocess.run(["/bin/zsh", os.path.join(self.repo, "scripts", "link.sh")], env=env, capture_output=True, text=True)

    def make_prezto(self):
        """A stand-in for the Prezto checkout: only the files init.sh links."""
        for name in PREZTO_RUNCOMS + ["README.md"]:
            write(os.path.join(self.home, ".zprezto", "runcoms", name), f"prezto {name}\n")

    def run_prezto_links(self):
        """Call the function init.sh uses, under set -e as init.sh does."""
        script = (
            'source "$1/scripts/lib/common.sh"; source "$1/scripts/lib/messages.sh"; '
            'source "$1/scripts/lib/backup_link.sh"; set -e; link_prezto_runcoms'
        )
        env = {"PATH": "/usr/bin:/bin", "HOME": self.home, "LANG": "ja_JP.UTF-8"}
        return subprocess.run(["/bin/zsh", "-c", script, "prezto-links", self.repo], env=env, capture_output=True, text=True)

    def prezto_target(self, name):
        return os.path.join(self.home, ".zprezto", "runcoms", name)

    def not_linked_to_prezto(self, names):
        return [
            name
            for name in names
            if not os.path.islink(self.path("." + name)) or os.readlink(self.path("." + name)) != self.prezto_target(name)
        ]

    def path(self, destination):
        return os.path.join(self.home, destination)

    def backups(self):
        folder = os.path.join(self.repo, "backup")
        return sorted(os.listdir(folder)) if os.path.isdir(folder) else []

    def check_links(self, label):
        wrong = [
            dst
            for dst, src in self.links.items()
            if not os.path.islink(self.path(dst)) or os.readlink(self.path(dst)) != os.path.join(self.repo, src)
        ]
        note(not wrong, label, f"リンクになっていない、または向き先が違う: {', '.join(wrong)}")


def scenarios(tmp):
    print("[何も無いホーム]", flush=True)
    box = Sandbox(tmp, "empty")
    if not note(len(box.links) > 0, f"link.sh からリンクの一覧を読み取れる（{len(box.links)} 件）"):
        return
    result = box.run()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    box.check_links("すべてリポジトリのファイルへのリンクになる")
    note(box.backups() == [], "退避は行われない", f"backup/ の中身: {box.backups()}")

    print("\n[すでに設定があるホーム]", flush=True)
    box = Sandbox(tmp, "existing")
    write(box.path(".zshrc"), "old zshrc\n")
    write(box.path(".gitconfig"), "old gitconfig\n")
    write(box.path(".config/mise/config.toml"), "old mise config\n")
    write(box.path(".config/zed/settings.json"), "old zed settings\n")
    write(box.path(".config/ccstatusline/settings.json"), "old ccstatusline settings\n")
    write(os.path.join(box.elsewhere, "vimrc"), "someone else's vimrc\n")
    write(os.path.join(box.elsewhere, "tmux.conf"), "someone else's tmux.conf\n")
    os.symlink(os.path.join(box.elsewhere, "vimrc"), box.path(".vimrc"))
    os.symlink(os.path.join(box.elsewhere, "tmux.conf"), box.path(".tmux.conf"))
    result = box.run()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    box.check_links("すべてリポジトリのファイルへのリンクになる")
    folders = box.backups()
    if note(len(folders) == 1, "退避先のフォルダが 1 つできる", f"backup/ の中身: {folders}"):
        kept = os.path.join(box.repo, "backup", folders[0])
        found = sorted(os.path.relpath(os.path.join(d, f), kept) for d, _, files in os.walk(kept) for f in files)
        expected = [".config/ccstatusline/settings.json", ".config/mise/config.toml", ".config/zed/settings.json", ".gitconfig", ".zshrc"]
        note(found == expected, "通常のファイルだった 5 つだけが、ホームと同じ場所関係で退避される", str(found))
        note(read(os.path.join(kept, ".config/zed/settings.json")) == "old zed settings\n", "同じ名前の設定ファイルが上書きし合わない（Zed）")
        note(read(os.path.join(kept, ".config/ccstatusline/settings.json")) == "old ccstatusline settings\n", "同じ名前の設定ファイルが上書きし合わない（ccstatusline）")
        note(read(os.path.join(kept, ".zshrc")) == "old zshrc\n", "退避した .zshrc の中身が元のまま")
        note(read(os.path.join(kept, ".gitconfig")) == "old gitconfig\n", "退避した .gitconfig の中身が元のまま")
        note(read(os.path.join(kept, ".config/mise/config.toml")) == "old mise config\n", "退避した mise の設定の中身が元のまま")
        note(all(name in result.stdout for name in (".zshrc", ".gitconfig", "config.toml")), "退避したことを画面に出す", result.stdout[-300:])
    note(read(os.path.join(box.elsewhere, "vimrc")) == "someone else's vimrc\n", "リンクだった .vimrc の向き先は消えない")
    note(read(os.path.join(box.elsewhere, "tmux.conf")) == "someone else's tmux.conf\n", "リンクだった .tmux.conf の向き先は書き換えられない")

    print("\n[同じホームでもう一度]", flush=True)
    result = box.run()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    box.check_links("リンクはそのまま")
    note(box.backups() == folders, "退避先は増えない", f"backup/ の中身: {box.backups()}")


def prezto_scenarios(tmp):
    print("\n[Prezto のリンク: 何も無いホーム]", flush=True)
    box = Sandbox(tmp, "prezto-empty")
    box.make_prezto()
    result = box.run_prezto_links()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    wrong = box.not_linked_to_prezto(PREZTO_RUNCOMS)
    note(not wrong, "6 つとも Prezto のファイルへのリンクになる", f"違うもの: {', '.join(wrong)}")
    note(not os.path.lexists(box.path(".README.md")), "README はリンクしない")
    note(box.backups() == [], "退避は行われない", f"backup/ の中身: {box.backups()}")

    print("\n[Prezto のリンク: 既に .zprofile と .zshrc があるホーム]", flush=True)
    box = Sandbox(tmp, "prezto-existing")
    box.make_prezto()
    write(box.path(".zprofile"), "added by another app\n")
    write(box.path(".zshrc"), "my own zshrc\n")
    write(os.path.join(box.elsewhere, "zpreztorc"), "linked by link.sh\n")
    os.symlink(os.path.join(box.elsewhere, "zpreztorc"), box.path(".zpreztorc"))
    result = box.run_prezto_links()
    note(result.returncode == 0, "既にファイルがあっても止まらない", (result.stdout + result.stderr)[-300:])
    wrong = box.not_linked_to_prezto(["zlogin", "zlogout", "zprofile", "zshenv", "zshrc"])
    note(not wrong, "リンクでなかった 5 つは Prezto のファイルへのリンクになる", f"違うもの: {', '.join(wrong)}")
    note(os.readlink(box.path(".zpreztorc")) == os.path.join(box.elsewhere, "zpreztorc"), "既にリンクだった .zpreztorc は張り替えない")
    folders = box.backups()
    if note(len(folders) == 1, "退避先のフォルダが 1 つできる", f"backup/ の中身: {folders}"):
        kept = os.path.join(box.repo, "backup", folders[0])
        note(sorted(os.listdir(kept)) == [".zprofile", ".zshrc"], "通常のファイルだった 2 つだけが退避される", str(sorted(os.listdir(kept))))
        note(read(os.path.join(kept, ".zprofile")) == "added by another app\n", "退避した .zprofile の中身が元のまま")
        note(read(os.path.join(kept, ".zshrc")) == "my own zshrc\n", "退避した .zshrc の中身が元のまま")

    print("\n[Prezto のリンク: 同じホームでもう一度]", flush=True)
    result = box.run_prezto_links()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    note(box.backups() == folders, "退避先は増えない", f"backup/ の中身: {box.backups()}")
    note(os.readlink(box.path(".zpreztorc")) == os.path.join(box.elsewhere, "zpreztorc"), ".zpreztorc はそのまま")

    print("\n[Prezto のリンク: 途中で止まった状態（一部だけリンク済み）]", flush=True)
    box = Sandbox(tmp, "prezto-partial")
    box.make_prezto()
    os.symlink(box.prezto_target("zlogin"), box.path(".zlogin"))
    result = box.run_prezto_links()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    wrong = box.not_linked_to_prezto(PREZTO_RUNCOMS)
    note(not wrong, "足りなかったリンクが補われる", f"違うもの: {', '.join(wrong)}")


def main():
    with tempfile.TemporaryDirectory(prefix="dotfiles-link-scenarios-") as tmp:
        scenarios(tmp)
        prezto_scenarios(tmp)
    print(f"\n結果: ok {passed} / FAIL {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

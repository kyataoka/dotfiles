#!/usr/bin/env python3
"""Scenario tests for scripts/link.sh, run against a home folder that is not yours.

link.sh replaces files in the home folder with links, so it is never run in place.
scripts/ and files/ are copied into a temporary folder and the copy's link.sh is run
there with HOME pointing at another temporary folder. Everything it writes, including
the backups of the files it replaces, stays inside those folders, which are removed at
the end. PATH is /usr/bin:/bin; nothing is installed.

Usage: python3 tests/link_scenarios.py [repository root]
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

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
        note(sorted(os.listdir(kept)) == [".gitconfig", ".zshrc", "config.toml"], "通常のファイルだった 3 つだけが退避される", str(sorted(os.listdir(kept))))
        note(read(os.path.join(kept, ".zshrc")) == "old zshrc\n", "退避した .zshrc の中身が元のまま")
        note(read(os.path.join(kept, ".gitconfig")) == "old gitconfig\n", "退避した .gitconfig の中身が元のまま")
        note(read(os.path.join(kept, "config.toml")) == "old mise config\n", "退避した mise の設定の中身が元のまま")
        note(all(name in result.stdout for name in (".zshrc", ".gitconfig", "config.toml")), "退避したことを画面に出す", result.stdout[-300:])
    note(read(os.path.join(box.elsewhere, "vimrc")) == "someone else's vimrc\n", "リンクだった .vimrc の向き先は消えない")
    note(read(os.path.join(box.elsewhere, "tmux.conf")) == "someone else's tmux.conf\n", "リンクだった .tmux.conf の向き先は書き換えられない")

    print("\n[同じホームでもう一度]", flush=True)
    result = box.run()
    note(result.returncode == 0, "正常に終わる", (result.stdout + result.stderr)[-300:])
    box.check_links("リンクはそのまま")
    note(box.backups() == folders, "退避先は増えない", f"backup/ の中身: {box.backups()}")


def main():
    with tempfile.TemporaryDirectory(prefix="dotfiles-link-scenarios-") as tmp:
        scenarios(tmp)
    print(f"\n結果: ok {passed} / FAIL {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

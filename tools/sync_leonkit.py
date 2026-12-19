"""Copy LeonKit (leonkit/ in this repo) into an addon folder: its Lua files into <addon>/LeonKit/, the fonts into
<addon>/Fonts/ and the corner pictures into <addon>/Media/.

LeonKit's source lives only here. Each of Leon's addons carries a copy (an embedded library: players install nothing
extra, and at load the newest copy defines the library for all of them). Never edit a copy inside an addon: change
leonkit/, then run this.

    python tools/sync_leonkit.py                       # into this repo's addon/BeautifulUI
    python tools/sync_leonkit.py --to ../leon-s-loot-goblin/addon/LootGoblin   # into another addon's folder
    python tools/sync_leonkit.py --check               # exit 1 if a copy differs from leonkit/ (the tests run this)

Bump MINOR in leonkit/LeonKit.lua with every change, so the newest copy wins in game. Only the standard library is used.
"""
import argparse
import filecmp
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "leonkit")
DEFAULT = os.path.join(ROOT, "addon", "BeautifulUI")
# (folder in leonkit/, folder in the addon, which files)
PARTS = [("", "LeonKit", ".lua"), ("Fonts", "Fonts", None), ("Media", "Media", ".tga")]


def pairs(target):
    for src_sub, dst_sub, ext in PARTS:
        src_dir = os.path.join(SRC, src_sub)
        for name in sorted(os.listdir(src_dir)):
            path = os.path.join(src_dir, name)
            if not os.path.isfile(path) or (ext and not name.endswith(ext)):
                continue
            yield path, os.path.join(target, dst_sub, name)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--to", default=DEFAULT, help="the addon folder (the one with the .toc)")
    ap.add_argument("--check", action="store_true", help="only compare; exit 1 on a difference")
    a = ap.parse_args()
    target = os.path.abspath(a.to)
    if not any(f.endswith(".toc") for f in os.listdir(target)):
        sys.exit("%s has no .toc: point --to at an addon folder" % target)
    differ = []
    for src, dst in pairs(target):
        same = os.path.exists(dst) and filecmp.cmp(src, dst, shallow=False)
        if a.check:
            if not same:
                differ.append(os.path.relpath(dst, target))
            continue
        if not same:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
            print("copied", os.path.relpath(dst, target))
    if a.check:
        if differ:
            print("out of date in %s: %s (run tools/sync_leonkit.py)" % (target, ", ".join(differ)))
            sys.exit(1)
        print("LeonKit copy in %s matches leonkit/" % target)


if __name__ == "__main__":
    main()

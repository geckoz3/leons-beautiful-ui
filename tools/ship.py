"""Ship a change as a pull request, merge it, and get the install list for the player's AddOns folder.

Every change to Leon's Beautiful UI goes through a pull request with a detailed description, merged straight away
(see .claude/skills/ship-addon/SKILL.md). This script does the mechanical part:

    python tools/ship.py pr --branch enchant-fixes --title "Enchants: ..." --body body.md
        runs both test suites (stops on a failure), commits everything on a new branch, pushes it, opens the pull
        request (your body + an automatic section: tests, files, whether the game needs a restart), squash-merges it,
        deletes the branch, puts you back on an up-to-date main, and prints the addon files the merge changed.
        --open-only stops after opening the pull request (for when the player merges it themselves), and
        --message takes the commit message from a file (default: the title).

    python tools/ship.py install --listing listing.json [--files a.lua b.lua | --all]
        copies addon files to /mnt/user-data/outputs/ship/ and prints the device_commit_files payload: each file's
        devicePath in the player's AddOns folder, with expectedMtimeMs from listing.json (the JSON that
        device_list_dir returned for that folder) for files already there. Without --files it uses the files the
        last `pr` merge changed (kept in /tmp/ship_last.json); --all sends every addon file.

GitHub: geckoz3/leons-beautiful-ui through `gh api` (GraphQL is blocked in these sessions), or, on a PC without the
GitHub CLI, its REST API with the token git already uses for github.com (`git credential fill`).
Before merging, `pr` waits for the pull request's checks (the Tests workflow) and stops without merging when one fails
(--no-wait merges at once).
Test suites: every tests/test_*.py; each must end with "all passed".
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "geckoz3/leons-beautiful-ui"
ADDON = os.path.join(ROOT, "addon", "BeautifulUI")
DEVICE = r"F:\World of Warcraft\_forever_\Interface\AddOns\BeautifulUI"
OUT = "/mnt/user-data/outputs/ship" if os.path.isdir("/mnt/user-data/outputs") else os.path.join(tempfile.gettempdir(), "bui-ship")
LAST = os.path.join(tempfile.gettempdir(), "ship_last.json")


def run(*cmd, check=True, capture=True):
    r = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=capture)
    if check and r.returncode != 0:
        sys.exit(f"failed: {' '.join(cmd)}\n{r.stdout}\n{r.stderr}")
    return r.stdout.strip() if capture else ""


def to_main():
    """Back to an up-to-date main; in a second worktree (main is checked out elsewhere), main's tip, detached."""
    run("git", "fetch", "-q", "origin", "main")
    if subprocess.run(["git", "checkout", "-q", "main"], cwd=ROOT, capture_output=True).returncode == 0:
        run("git", "merge", "-q", "--ff-only", "origin/main")
    else:
        run("git", "checkout", "-q", "--detach", "origin/main")


def tests():
    """Both suites; returns a line per suite with its count of checks."""
    lines = []
    for t in sorted("tests/" + f for f in os.listdir(os.path.join(ROOT, "tests")) if f.startswith("test_") and f.endswith(".py")):
        r = subprocess.run([sys.executable, t], cwd=ROOT, text=True, capture_output=True)
        out = r.stdout
        ok = out.strip().endswith("all passed")
        n = len(re.findall(r"(?m)^ok ", out))
        if not ok:
            fails = "\n".join(l for l in out.splitlines() if l.startswith("FAIL"))
            sys.exit(f"{t} failed:\n{fails or out[-2000:]}\n{r.stderr[-2000:]}")
        lines.append(f"- `{t}`: all passed ({n} checks)")
    return lines


_TOKEN = []


def token():
    """The token git uses for github.com (Git Credential Manager), read once."""
    if not _TOKEN:
        r = subprocess.run(["git", "credential", "fill"], input="protocol=https\nhost=github.com\n\n", cwd=ROOT,
                           text=True, capture_output=True)
        t = dict(l.split("=", 1) for l in r.stdout.splitlines() if "=" in l).get("password")
        if not t:
            sys.exit("no GitHub CLI and no github.com token from git credential fill")
        _TOKEN.append(t)
    return _TOKEN[0]


def gh(method, path, **fields):
    if shutil.which("gh"):
        args = ["gh", "api", "-X", method, f"repos/{REPO}/{path}"]
        for k, v in fields.items():
            args += ["-f", f"{k}={v}"]
        return json.loads(run(*args) or "{}")
    req = urllib.request.Request(f"https://api.github.com/repos/{REPO}/{path}", method=method,
                                 data=json.dumps(fields).encode() if fields else None,
                                 headers={"Authorization": f"Bearer {token()}", "Accept": "application/vnd.github+json",
                                          "User-Agent": "ship.py", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        sys.exit(f"GitHub {method} {path}: {e.code} {e.read().decode(errors='replace')[:500]}")


def wait_checks(sha, timeout=1800):
    """Wait until every check on the commit has finished; returns (ok, summary)."""
    end = time.time() + timeout
    while time.time() < end:
        runs = gh("GET", f"commits/{sha}/check-runs").get("check_runs", [])
        if runs and all(r["status"] == "completed" for r in runs):
            bad = [f"{r['name']}: {r['conclusion']}" for r in runs if r["conclusion"] not in ("success", "skipped", "neutral")]
            return not bad, ", ".join(bad) or f"{len(runs)} checks passed"
        time.sleep(15)
    return False, "checks still running after %d minutes" % (timeout // 60)


def cmd_pr(a):
    body = open(a.body, encoding="utf-8").read() if a.body else ""
    t = tests()
    run("git", "fetch", "-q", "origin")
    base = run("git", "rev-parse", "origin/main")
    run("git", "checkout", "-q", "-B", a.branch)
    run("git", "add", "-A")
    if not run("git", "status", "--porcelain"):
        sys.exit("nothing to commit")
    msg = open(a.message, encoding="utf-8").read() if a.message else a.title
    run("git", "commit", "-q", "-m", msg)
    files = run("git", "diff", "--name-only", base, "HEAD").splitlines()
    addon = [f[len("addon/BeautifulUI/"):] for f in files if f.startswith("addon/BeautifulUI/")]
    # A restart is only for what the game reads at startup: files added, removed or renamed, or a TOC change other than
    # its version line (the file list, the icon, the addon menu). A new version number works with /reload; only the
    # AddOns list shows the old one until the next start.
    moved = run("git", "diff", "--name-only", "--diff-filter=ADR", base, "HEAD").splitlines()
    toc = run("git", "diff", "-U0", base, "HEAD", "--", "addon/BeautifulUI/BeautifulUI.toc").splitlines()
    tocChanged = [l for l in toc if l[:1] in "+-" and not l.startswith(("+++", "---"))
                  and not l[1:].startswith("## Version:")]
    restart = any(f.startswith("addon/BeautifulUI/") for f in moved) or bool(tocChanged)
    auto = ["", "## Checks", *t, "", "## Files", *[f"- `{f}`" for f in files], "",
            "## In game", ("No addon files changed: nothing to do in game." if not addon else
                           "Full game restart needed (a file was added, removed or renamed, or the TOC's file list or settings changed)." if restart else "`/reload` is enough."),
            "", "_Opened by Claude through tools/ship.py; the player merges it._" if a.open_only else
            "_Opened and merged by Claude through tools/ship.py._", "",
            "\U0001F916 Generated with [Claude Code](https://claude.com/claude-code)"]
    run("git", "push", "-q", "-f", "-u", "origin", a.branch)
    owner = REPO.split("/")[0]
    open_prs = gh("GET", f"pulls?head={owner}:{a.branch}&state=open")
    if open_prs:
        # a second try after a failed check: the same pull request, its text brought up to date
        pr = gh("PATCH", f"pulls/{open_prs[0]['number']}", title=a.title, body=body + "\n" + "\n".join(auto))
    else:
        pr = gh("POST", "pulls", title=a.title, head=a.branch, base="main", body=body + "\n" + "\n".join(auto))
    num = pr["number"]
    if a.open_only:
        to_main()
        json.dump({"files": addon, "restart": restart, "pr": num, "sha": None}, open(LAST, "w"))
        print(json.dumps({"pr": num, "url": pr.get("html_url"), "merged": False, "branch": a.branch,
                          "addonFiles": addon, "restart": restart}, indent=1))
        return
    if not a.no_wait:
        ok, summary = wait_checks(pr["head"]["sha"])
        print(f"checks: {summary}", file=sys.stderr)
        if not ok:
            sys.exit(f"not merged: pull request #{num} ({pr.get('html_url')}) has a failing check: {summary}")
    m = gh("PUT", f"pulls/{num}/merge", merge_method="squash", commit_title=f"{a.title} (#{num})")
    run("git", "push", "-q", "origin", "--delete", a.branch, check=False)
    to_main()
    run("git", "branch", "-q", "-D", a.branch, check=False)
    json.dump({"files": addon, "restart": restart, "pr": num, "sha": m.get("sha")}, open(LAST, "w"))
    print(json.dumps({"pr": num, "url": pr.get("html_url"), "merged": m.get("merged"), "sha": m.get("sha"),
                      "addonFiles": addon, "restart": restart}, indent=1))


def cmd_install(a):
    listing = json.load(open(a.listing)) if a.listing else {"entries": []}
    have = {}
    for e in listing.get("entries", []):
        if e.get("type") == "file":
            have[e["name"].replace("\\", "/")] = e.get("mtimeMs")
    if a.all:
        files = [os.path.relpath(os.path.join(d, f), ADDON).replace("\\", "/") for d, _, fs in os.walk(ADDON) for f in fs]
    elif a.files:
        files = a.files
    else:
        files = json.load(open(LAST))["files"]
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    payload = []
    for f in sorted(files):
        src = os.path.join(ADDON, f)
        if not os.path.exists(src):
            continue  # deleted in the repo: the player deletes it (device tools can't)
        dst = os.path.join(OUT, f)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
        e = {"stagedPath": dst, "devicePath": DEVICE + "\\" + f.replace("/", "\\")}
        if f in have and have[f]:
            e["expectedMtimeMs"] = have[f]
        payload.append(e)
    missing = [f for f in files if not os.path.exists(os.path.join(ADDON, f))]
    print(json.dumps(payload))
    if missing:
        print("deleted in the repo (ask the player to delete): " + ", ".join(missing), file=sys.stderr)


p = argparse.ArgumentParser()
sub = p.add_subparsers(dest="cmd", required=True)
s = sub.add_parser("pr")
s.add_argument("--branch", required=True)
s.add_argument("--title", required=True)
s.add_argument("--body", help="markdown file with the description")
s.add_argument("--message", help="file with the commit message (default: the title)")
s.add_argument("--open-only", action="store_true", help="open the pull request but don't merge it")
s.add_argument("--no-wait", action="store_true", help="merge without waiting for the pull request's checks")
s.set_defaults(fn=cmd_pr)
s = sub.add_parser("install")
s.add_argument("--listing", help="device_list_dir JSON of the AddOns/BeautifulUI folder (recursive)")
s.add_argument("--files", nargs="*")
s.add_argument("--all", action="store_true")
s.set_defaults(fn=cmd_install)
a = p.parse_args()
a.fn(a)

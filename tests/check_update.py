#!/usr/bin/env python3
"""Checks frc update on made-up repositories: Fahr (a copy of frc), nanoFahr and microFahr, each a clone of a bare origin, side by side.
microFahr's Makefile and its mfc are stand-ins that write files, and ccomp is a stand-in on PATH, so nothing real is built.

- Up to date, and a first build of frc; an update of Fahr, which builds frc again, and of microFahr, which builds it and then frc.
- Left as it is, with why: changes not committed, another branch, detached, commits of its own and new ones on origin; and microFahr not
  built while nanoFahr is on another branch.
- A fetch that fails and a build that fails end with 1, and keep the old build; --dry-run and --no-build change what they say they do not;
  --only updates one repository.

usage: check_update.py
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bad = []
G = ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "init.defaultBranch=main", "-c", "advice.detachedHead=false"]


def same(what, got, want):
    if got != want:
        bad.append(f"{what}: gives\n{got!r}\nand not\n{want!r}")


def git(d, *args):
    return subprocess.run(["git", "-C", d, *G, *args], check=True, capture_output=True, text=True).stdout.strip()


def commit(d, name, text="x"):
    with open(os.path.join(d, name), "w") as f:
        f.write(text)
    git(d, "add", name)
    git(d, "commit", "-q", "-m", name)


MAKEFILE = """.PHONY: build/mfc build/mfrun build/nfas
build/mfc build/mfrun build/nfas: host/mfrun.c
\tmkdir -p build
\t[ ! -f fail ]
\tprintf '#!/bin/sh\\nwhile [ $$# -gt 2 ]; do shift; done\\necho built > "$$2"\\nchmod +x "$$2"\\n' > build/mfc
\tchmod +x build/mfc
\ttouch build/mfrun build/nfas
\tchmod +x build/mfrun
"""

with tempfile.TemporaryDirectory() as top:
    top = os.path.realpath(top)
    work, side, origin = (os.path.join(top, d) for d in ("work", "side", "origin"))
    # The three repositories: made in work, pushed to a bare origin, and cloned side by side
    os.makedirs(os.path.join(work, "Fahr"))
    for part in ("frc", "tests", "docs"):
        shutil.copytree(os.path.join(ROOT, part), os.path.join(work, "Fahr", part), ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copy(os.path.join(ROOT, "VERSION"), os.path.join(work, "Fahr", "VERSION"))
    os.makedirs(os.path.join(work, "nanoFahr", "tools"))
    open(os.path.join(work, "nanoFahr", "tools", "nfas.c"), "w").close()
    os.makedirs(os.path.join(work, "microFahr", "host"))
    open(os.path.join(work, "microFahr", "host", "mfrun.c"), "w").close()
    open(os.path.join(work, "microFahr", "Makefile"), "w").write(MAKEFILE)
    open(os.path.join(work, "microFahr", ".gitignore"), "w").write("build/\nfail\n")
    os.makedirs(side)
    for name in ("Fahr", "nanoFahr", "microFahr"):
        w = os.path.join(work, name)
        git(w, "init", "-q")
        git(w, "add", ".")
        git(w, "commit", "-q", "-m", "first")
        subprocess.run(["git", *G, "clone", "-q", "--bare", w, os.path.join(origin, name + ".git")], check=True)
        git(w, "remote", "add", "origin", os.path.join(origin, name + ".git"))
        git(w, "fetch", "-q", "origin")
        subprocess.run(["git", *G, "clone", "-q", os.path.join(origin, name + ".git"), os.path.join(side, name)], check=True)
    # microFahr is built once, as after a clone
    subprocess.run(["make", "-s", "-C", os.path.join(side, "microFahr"), "build/mfc"], check=True, capture_output=True)
    bin_ = os.path.join(top, "bin")
    os.makedirs(bin_)
    with open(os.path.join(bin_, "ccomp"), "w") as f:
        f.write("#!/bin/sh\n")
    os.chmod(os.path.join(bin_, "ccomp"), 0o755)
    env = {k: v for k, v in os.environ.items() if k not in ("NANOFAHR", "MFAHR", "HOLDIR", "CAKEMLDIR", "NO_COLOR")}
    env.update(FRC_COLOR="never", PATH=bin_ + os.pathsep + env["PATH"])
    frc = os.path.join(side, "Fahr", "frc", "frc")

    def update(*args):
        r = subprocess.run([frc, "update", *args], capture_output=True, text=True, env=env, timeout=300)
        # The lines before frc version's
        return r.returncode, re.split(r"\n\nfrc \d", r.stdout)[0].rstrip("\n").split("\n"), r.stderr

    def push(name, file):
        commit(os.path.join(work, name), file)
        git(os.path.join(work, name), "push", "-q", "origin", "main")

    def short(name, ref="HEAD"):
        return git(os.path.join(side, name), "rev-parse", "--short", ref)

    def fixed(lines):
        # The time a build took changes
        return [re.sub(r"in \d+(m \d+)?s$", "in T", line) for line in lines]

    status, lines, err = update()
    same("up to date, and frc not built yet", (status, fixed(lines), err), (0, [
        f"Fahr        up to date: main at {short('Fahr')}",
        f"nanoFahr    up to date: main at {short('nanoFahr')}",
        f"microFahr   up to date: main at {short('microFahr')}",
        "",
        "microFahr   not built: nothing it is made of changed",
        f"frc         built: build/frc from {short('Fahr')} with microFahr's mfc, in T"], ""))
    same("frc's build", open(os.path.join(side, "Fahr", "build", "frc")).read(), "built\n")
    same("up to date, and nothing to build", update()[1][-1], "frc         not built: nothing it is made of changed")

    # An update of Fahr builds frc; of microFahr, builds microFahr and then frc
    old = short("Fahr")
    push("Fahr", "a")
    push("microFahr", "b")
    oldm = short("microFahr")
    status, lines, err = update()
    same("an update", (status, fixed(lines)), (0, [
        f"Fahr        updated: main, {old}..{short('Fahr')}, 1 commit",
        f"nanoFahr    up to date: main at {short('nanoFahr')}",
        f"microFahr   updated: main, {oldm}..{short('microFahr')}, 1 commit",
        "",
        "microFahr   built: build/mfc, build/mfrun and build/nfas, in T",
        f"frc         built: build/frc from {short('Fahr')} with microFahr's mfc, in T"]))

    # --dry-run fetches and changes nothing; --no-build updates and builds nothing
    push("Fahr", "c")
    before = short("Fahr")
    status, lines, err = update("--dry-run")
    same("--dry-run", (status, lines[0], lines[-1], short("Fahr")),
         (0, f"Fahr        would update: main, {before}..{short('Fahr', 'origin/main')}, 1 commit",
          "frc         would build: build/frc with microFahr's mfc", before))
    status, lines, err = update("--no-build")
    same("--no-build", (status, lines[0], len(lines), short("Fahr")),
         (0, f"Fahr        updated: main, {before}..{short('Fahr', 'origin/main')}, 1 commit", 3, short("Fahr", "origin/main")))
    # --only: one repository
    status, lines, err = update("--only", "nanoFahr", "--no-build")
    same("--only nanoFahr", (status, lines), (0, [f"nanoFahr    up to date: main at {short('nanoFahr')}"]))
    same("--only, with no such repository", update("--only", "x")[0], 2)

    # Left as it is: another branch, with origin moved on, so microFahr is not built; changes not committed; detached; diverged
    nano = os.path.join(side, "nanoFahr")
    git(nano, "switch", "-q", "-c", "feature")
    push("nanoFahr", "d")
    push("microFahr", "e")
    status, lines, err = update()
    same("nanoFahr on another branch", (status, lines[1], lines[4]), (0,
         "nanoFahr    skipped: on feature, not main; origin/main is 1 commit on. frc update changes only a clean main",
         "microFahr   skipped: not built: nanoFahr is on feature, not main, and mfc and mfrun would take that in. Build it by hand with make"))
    same("nothing was switched", git(nano, "branch", "--show-current"), "feature")
    git(nano, "switch", "-q", "main")
    open(os.path.join(nano, "tools", "nfas.c"), "w").write("changed")
    same("changes not committed", update("--only", "nanoFahr")[1][0], "nanoFahr    skipped: changes not committed in 1 file")
    same("and kept", open(os.path.join(nano, "tools", "nfas.c")).read(), "changed")
    git(nano, "checkout", "-q", "--", "tools/nfas.c")
    git(nano, "switch", "-q", "--detach", "HEAD")
    same("detached", update("--only", "nanoFahr")[1][0], f"nanoFahr    skipped: not on a branch (detached at {short('nanoFahr')}); origin/main is 1 commit on. frc update changes only a clean main")
    git(nano, "switch", "-q", "main")
    commit(nano, "own")
    same("diverged", update("--only", "nanoFahr")[1][0], "nanoFahr    skipped: main has 1 commit of its own, and origin/main 1 new: merge or rebase it by hand")
    git(nano, "reset", "-q", "--hard", "origin/main")

    # A build that fails keeps the old one, and ends with 1; so does a fetch that fails
    micro = os.path.join(side, "microFahr")
    open(os.path.join(micro, "fail"), "w").close()
    push("microFahr", "f")
    mfc = open(os.path.join(micro, "build", "mfc")).read()
    status, lines, err = update("--only", "microFahr")
    same("a build that fails", (status, lines[2], open(os.path.join(micro, "build", "mfc")).read()),
         (1, "microFahr   failed: make ended with 2; the old build is kept. Its last lines:", mfc))
    git(os.path.join(side, "Fahr"), "remote", "set-url", "origin", os.path.join(top, "none.git"))
    status, lines, err = update("--only", "Fahr")
    same("a fetch that fails", (status, lines[0].startswith("Fahr        failed: could not fetch origin: ")), (1, True))

for b in bad:
    print(b)
print("update: up to date, updates and what they build, what is left as it is and why, failures, --dry-run, --no-build and --only"
      if not bad else f"{len(bad)} are wrong")
sys.exit(1 if bad else 0)

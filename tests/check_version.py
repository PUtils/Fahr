#!/usr/bin/env python3
"""Checks frc version and frc/install.sh, with a made-up nanoFahr and microFahr: the lines and columns of frc version, --short and
--version, its colours, what it says of what it cannot find, and a link made by install.sh, which runs frc from another folder.

usage: check_version.py
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAUNCHER = os.path.join(ROOT, "frc", "frc")
bad = []


def same(what, got, want):
    if got != want:
        bad.append(f"{what}: gives\n{got!r}\nand not\n{want!r}")


def run(*args, env=None, cwd=None):
    r = subprocess.run(list(args), capture_output=True, text=True, timeout=60, env=env, cwd=cwd)
    return r.returncode, r.stdout, r.stderr


def git(d, *args):
    subprocess.run(["git", "-C", d, "-c", "user.name=t", "-c", "user.email=t@t", *args], check=True, capture_output=True)


with tempfile.TemporaryDirectory() as d:
    nano, micro = os.path.join(d, "nanoFahr"), os.path.join(d, "microFahr")
    os.makedirs(os.path.join(nano, "build"))
    os.makedirs(os.path.join(nano, "tools"))
    open(os.path.join(nano, "tools", "nfas.c"), "w").close()
    os.makedirs(os.path.join(micro, "build"))
    open(os.path.join(nano, "VERSION"), "w").write("0.2.0\n")
    open(os.path.join(nano, "backends.txt"), "w").write(
        "# made up\ntarget arm64-macos proved build/nfrun Arm64\ntarget wasm tested build/web/nfweb.wasm WebAssembly\n"
        "target x86-64 cakeml-unbuilt - x86-64\ntarget dos none - DOS\n\nmodule f64\nmodule q64\n")
    open(os.path.join(nano, "build", "nfrun"), "w").close()
    git(nano, "init", "-q")
    git(nano, "add", ".")
    git(nano, "commit", "-q", "-m", "a")
    git(nano, "tag", "v0.2.0")
    open(os.path.join(nano, "x"), "w").close()
    git(nano, "add", "x")
    git(nano, "commit", "-q", "-m", "b")
    open(os.path.join(micro, "VERSION"), "w").write("0.3.0\n")
    open(os.path.join(micro, "build", "mfrun"), "w").close()
    os.chmod(os.path.join(micro, "build", "mfrun"), 0o755)
    commit = subprocess.run(["git", "-C", nano, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    env = {k: v for k, v in os.environ.items() if k not in ("HOLDIR", "CAKEMLDIR", "NO_COLOR")}
    env.update(NANOFAHR=nano, MFAHR=os.path.join(micro, "build"), FRC_COLOR="never")
    status, out, err = run(LAUNCHER, "version", env=env)
    lines = out.splitlines()
    fahr = open(os.path.join(ROOT, "VERSION")).read().strip()
    same("frc version, its first line", re.fullmatch(rf"frc {re.escape(fahr)}(\+\d+)? \(Fahr \w+(-dirty)?, \d{{4}}-\d\d-\d\d\)", lines[0]) is not None, True)
    same("frc version, the rest", (status, err, lines[1:]), (0, "", [
        f"nanoFahr 0.2.0+1 ({commit}), in {os.path.realpath(nano)}",
        f"microFahr 0.3.0, in {os.path.realpath(os.path.join(micro, 'build'))}: frc build runs on its mfrun",
        "",
        "Backends            Tier                        Here",
        "  arm64-macos       proved and tested           built",
        "  wasm              tested, not proved          not built",
        "  x86-64            CakeML backend, not built   -",
        "  dos               no CakeML backend           -",
        "Modules             f64, q64, in every build",
        "",
        "HOL4                not set: HOLDIR, which frc prove needs",
        "CakeML              not set: CAKEMLDIR"]))
    same("frc version --short", run(LAUNCHER, "version", "--short", env=env), (0, lines[0] + "\n", ""))
    same("frc --version", run(LAUNCHER, "--version", env=env), (0, lines[0] + "\n", ""))
    same("frc version, with something after it", run(LAUNCHER, "version", "x", env=env)[0], 2)
    # Colour: tiers and Here in colour, the header bold, and nothing else changed
    painted = run(LAUNCHER, "version", env=dict(env, FRC_COLOR="always"))[1]
    same("frc version, in colour", ("\033[32mproved and tested\033[0m" in painted, "\033[33mtested, not proved\033[0m" in painted,
                                    "\033[2m-\033[0m" in painted, "\033[33mnot set: HOLDIR" in painted,
                                    re.sub("\033\\[[0-9;]*m", "", painted) == out), (True, True, True, True, True))
    # What it cannot find, and where nothing is set
    gone = dict(env, NANOFAHR=os.path.join(d, "none"), MFAHR=os.path.join(d, "none"), HOLDIR=os.path.join(d, "none"))
    status, out, err = run(LAUNCHER, "version", env=gone)
    same("frc version, with nothing found", (status, [line for line in out.splitlines() if "not " in line]), (0, [
        f"nanoFahr not found: NANOFAHR is {os.path.join(d, 'none')}",
        f"microFahr not found: MFAHR is {os.path.join(d, 'none')}",
        "Backends            not known: nanoFahr is not found",
        f"HOL4                not found: HOLDIR is {os.path.join(d, 'none')}",
        "CakeML              not set: CAKEMLDIR"]))
    # Side by side, as git clone of each into one folder makes them, frc needs no variable: it finds nanoFahr and microFahr next to Fahr,
    # also through a link, and a nanoFahr from before VERSION and backends.txt is found too, and says what it lacks
    side = os.path.join(d, "side")
    os.makedirs(side)
    shutil.copytree(os.path.join(ROOT, "frc"), os.path.join(side, "Fahr", "frc"))
    shutil.copy(os.path.join(ROOT, "VERSION"), os.path.join(side, "Fahr", "VERSION"))
    shutil.copytree(nano, os.path.join(side, "nanoFahr"))
    shutil.copytree(micro, os.path.join(side, "microFahr"))
    bare = {k: v for k, v in env.items() if k not in ("NANOFAHR", "MFAHR")}
    copy = os.path.join(side, "Fahr", "frc", "frc")
    status, out, err = run(copy, "version", env=bare)
    same("frc version, side by side with no variable", (status, out.splitlines()[1:3], out.splitlines()[5]), (0, [
        f"nanoFahr 0.2.0+1 ({commit}), in {os.path.realpath(os.path.join(side, 'nanoFahr'))}",
        f"microFahr 0.3.0, in {os.path.realpath(os.path.join(side, 'microFahr', 'build'))}: frc build runs on its mfrun"],
        "  arm64-macos       proved and tested           built"))
    run("sh", os.path.join(side, "Fahr", "frc", "install.sh"), os.path.join(d, "sidebin"), env=bare)
    same("frc version, side by side, through a link", run(os.path.join(d, "sidebin", "frc"), "version", env=bare, cwd=d)[1], out)
    os.remove(os.path.join(side, "nanoFahr", "VERSION"))
    os.remove(os.path.join(side, "nanoFahr", "backends.txt"))
    lines2 = run(copy, "version", env=bare)[1].splitlines()
    same("frc version, an older nanoFahr side by side", (lines2[1].startswith("nanoFahr (no VERSION) ("), lines2[4]),
         (True, "Backends            not known: this nanoFahr has no backends.txt"))
    # install.sh: a link in a folder, through which frc runs from anywhere
    status, out, err = run("sh", os.path.join(ROOT, "frc", "install.sh"), os.path.join(d, "bin"), env=env)
    link = os.path.join(d, "bin", "frc")
    same("install.sh", (status, os.path.islink(link), os.path.realpath(link) == os.path.realpath(LAUNCHER)), (0, True, True))
    same("frc through the link", (run(link, "--version", env=env, cwd=d)[1], run(link, "explain", "F0001", env=env, cwd=d)[1].splitlines()[0]),
         (lines[0] + "\n", "F0001: expected ; here"))
    os.makedirs(os.path.join(d, "other"))
    open(os.path.join(d, "other", "frc"), "w").close()
    status, out, err = run("sh", os.path.join(ROOT, "frc", "install.sh"), os.path.join(d, "other"), env=env)
    same("install.sh, over a file that is not a link", (status, os.path.islink(os.path.join(d, "other", "frc")), "is not a link" in err),
         (1, False, True))

for b in bad:
    print(b)
print("version: frc version, --short, --version, its colours, nanoFahr and microFahr side by side with no variable, what it cannot find,"
      " and install.sh" if not bad else f"{len(bad)} are wrong")
sys.exit(1 if bad else 0)

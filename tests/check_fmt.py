#!/usr/bin/env python3
"""Checks frc fmt: the canonical formatter.

It checks the three things fmt promises:
  * idempotent      — formatting what is already formatted changes nothing, so fmt(fmt(x)) == fmt(x).
  * meaning kept    — a formatted program builds to byte-for-byte the same bytecode as the original (for the programs that build).
  * canonical       — the fixtures under tests/fmt pin the one shape fmt writes: INPUT.fahr formats to INPUT.want, and INPUT.want is left alone.
It also checks the frc fmt command: it ends with 0 on a formatted file and 1 on one that is not, and --write makes a file formatted.

usage: check_fmt.py    MFC is where mfc is (to build frc if it is not built); MFAHR is where microFahr's nfas and mfrun are (for the build check).
Both default to next to this repository, as frc does.
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
FMT_AWK = os.path.join(ROOT, "frc", "fmt.awk")
FRC = os.path.join(ROOT, "build", "frc")
ENV = dict(os.environ)
ENV.setdefault("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))

FAILS = []


def check(name, cond, detail=""):
    print(("ok   " if cond else "FAIL ") + name + (("   " + detail) if detail and not cond else ""))
    if not cond:
        FAILS.append(name)


def fmt(path):
    """What fmt makes of a file: its exit code and its output bytes."""
    r = subprocess.run(["awk", "-f", FMT_AWK, path], capture_output=True, env=dict(ENV, LC_ALL="C"), timeout=120)
    return r.returncode, r.stdout


def fmt_bytes_of(data):
    """fmt of some bytes, through a temp file."""
    with tempfile.NamedTemporaryFile(suffix=".fahr", delete=False) as f:
        f.write(data)
        tmp = f.name
    try:
        return fmt(tmp)
    finally:
        os.remove(tmp)


def launch(*args, stdin=b""):
    r = subprocess.run([LAUNCHER, *args], input=stdin, capture_output=True, env=ENV, timeout=300)
    return r.returncode, r.stdout, r.stderr


def build_bytes(path, d):
    """A program's bytecode, or None if it does not build; with the exit code."""
    out = os.path.join(d, "a.bin")
    if os.path.exists(out):
        os.remove(out)
    r = subprocess.run([LAUNCHER, "build", path, "-o", out], capture_output=True, env=ENV, timeout=300, stdin=subprocess.DEVNULL)
    return r.returncode, (open(out, "rb").read() if os.path.exists(out) else None)


def source_files():
    """Every Fahr source the check runs over: the examples, the module example, and the fmt fixtures."""
    files = sorted(glob.glob(os.path.join(ROOT, "examples", "*.fahr")))
    files += sorted(glob.glob(os.path.join(ROOT, "examples", "modules", "*.fahr")))
    files += sorted(glob.glob(os.path.join(ROOT, "examples", "modules", "*.ifahr")))
    files += sorted(glob.glob(os.path.join(ROOT, "tests", "fmt", "*.fahr")))
    return files


def rel(p):
    return os.path.relpath(p, ROOT)


def main():
    if not os.path.exists(FRC):
        check_frc.build()

    with tempfile.TemporaryDirectory() as d:
        for path in source_files():
            name = rel(path)
            rc, formatted = fmt(path)
            if rc != 0:
                # 3 means fmt found its own output would hold different tokens — a formatter bug; anything else is a run error.
                check("token-safe: " + name, False, "fmt exited %d" % rc)
                continue
            check("token-safe: " + name, True)

            # Idempotent: formatting the output again changes nothing.
            rc2, again = fmt_bytes_of(formatted)
            check("idempotent: " + name, rc2 == 0 and again == formatted)

            # Meaning kept: for a program that builds, the formatted one builds to the very same bytes.
            if path.endswith(".fahr") and "modules" not in path:
                orc, obytes = build_bytes(path, d)
                if orc == 0 and obytes is not None:
                    ftmp = os.path.join(d, "f.fahr")
                    open(ftmp, "wb").write(formatted)
                    frc_, fbytes = build_bytes(ftmp, d)
                    check("build byte-identical: " + name, frc_ == 0 and fbytes == obytes)

            # Still valid Fahr: frc read of the formatted file is as clean as the original.
            oread = launch("read", path)[0]
            ftmp = os.path.join(d, os.path.basename(path))
            open(ftmp, "wb").write(formatted)
            fread = launch("read", ftmp)[0]
            check("read clean: " + name, oread == fread)

        # The fixtures pin the canonical shape.
        for src in sorted(glob.glob(os.path.join(ROOT, "tests", "fmt", "*.fahr"))):
            want = src[:-len(".fahr")] + ".want"
            if not os.path.exists(want):
                check("fixture has a .want: " + rel(src), False)
                continue
            wbytes = open(want, "rb").read()
            _, got = fmt(src)
            check("canonical: " + rel(src), got == wbytes, "fmt output is not its .want")
            # The .want is already canonical: formatting it changes nothing.
            wrc, wgot = fmt_bytes_of(wbytes)
            check("want is fixed: " + rel(want), wrc == 0 and wgot == wbytes)

        # The frc fmt command: 0 on a formatted file, 1 on one that is not, and --write makes it formatted.
        src = os.path.join(ROOT, "tests", "fmt", "spacing.fahr")
        want = open(src[:-len(".fahr")] + ".want", "rb").read()
        messy = os.path.join(d, "messy.fahr")
        open(messy, "wb").write(open(src, "rb").read())
        rc_check = launch("fmt", messy)[0]
        check("fmt ends 1 on an unformatted file", rc_check == 1)
        rc_write, out_w, _ = launch("fmt", messy, "--write")
        check("fmt --write ends 0", rc_write == 0)
        check("fmt --write made it canonical", open(messy, "rb").read() == want)
        rc_again, out_a, _ = launch("fmt", messy)
        check("fmt ends 0 on a formatted file", rc_again == 0 and out_a == b"")

    print()
    if FAILS:
        print("%d check(s) failed." % len(FAILS))
        sys.exit(1)
    print("all frc fmt checks passed.")


if __name__ == "__main__":
    main()

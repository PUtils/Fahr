#!/usr/bin/env python3
"""Tests hol/check: the bytecode frc and nfas make for small programs is checked, so fahrFileTheory.file_ok holds for it, and bytecode that was
changed is refused.

The programs are inside what the check covers: a main that calls nothing, with no globals, arrays or host calls, and whose numbers are panic ones.
Those whose result could be Undefined are built with underentry in fahr.config, so both ways frc starts a program are checked.

usage: check_built.py
Needs HOLDIR, the theories in hol/check built, and microFahr's nfas (MFAHR says where).
"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CHECK = os.path.join(ROOT, "hol", "check", "check.py")
TOOLS = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))

CHECKED = {
    "ret": "ngc panic i64 main() {\n    ret 42;\n}\n",
    "if": """ngc panic i64 main() {
    panic i64 x = 7;
    panic i64 y = x * 6 - 3;
    if (y > 30) {
        y = y - 30;
    } else {
        y = y + 1;
    }
    ret y;
}
""",
    "loop": """ngc panic i64 main() {
    panic i64 total = 0;
    for (i64 in 0..100 i = 0; i < 10; i++) {
        total = total + i;
    }
    ret total;
}
""",
    "break": """ngc panic i64 main() {
    panic i64 n = 0;
    for (panic i64 i = 0; i < 20; i++) {
        if (i == 5) {
            break;
        }
        n = n + 2;
    }
    ret n;
}
""",
    "continue": """ngc panic i64 main() {
    panic i64 s = 0;
    for (panic i64 i = 0; i < 6; i++) {
        if (i == 2) {
            continue;
        }
        s = s + i;
    }
    ret s;
}
""",
}

# What could be Undefined is said at the end of the program.
UNDERENTRY = {"loop", "break", "continue"}
CONFIG = "underentry print 70;\n"

# In "loop", i + 1 is the add of the 1 in r2 to i in r0. Making it a subtract is refused.
ADD = bytes.fromhex("10000002")
SUB = bytes.fromhex("11000002")


def write(d, src, config):
    path = os.path.join(d, "a.fahr")
    with open(path, "w", encoding="utf8") as f:
        f.write(src)
    if config:
        with open(os.path.join(d, "fahr.config"), "w", encoding="utf8") as f:
            f.write(CONFIG)
    return path


def check(src, config, nfb=None):
    with tempfile.TemporaryDirectory() as d:
        path = write(d, src, config)
        args = [sys.executable, CHECK, path] + (["--nfb", nfb] if nfb else [])
        r = subprocess.run(args, capture_output=True, text=True)
        return r.returncode == 0 and r.stdout.strip() == "checked", (r.stdout + r.stderr).strip()[-300:]


def bytecode(src, config, d):
    path = write(d, src, config)
    asm = subprocess.run([os.path.join(ROOT, "frc", "frc"), "asm", path], capture_output=True, text=True, check=True).stdout
    with open(os.path.join(d, "a.nfahr"), "w", encoding="utf8") as f:
        f.write(asm)
    subprocess.run([os.path.join(TOOLS, "nfas"), os.path.join(d, "a.nfahr"), "-o", os.path.join(d, "a.nfb")], check=True)
    return open(os.path.join(d, "a.nfb"), "rb").read()


def main():
    bad = 0
    for name, src in CHECKED.items():
        ok, out = check(src, name in UNDERENTRY)
        print(("checked  " if ok else "FAILED   ") + name + ("" if ok else ": " + out))
        bad += not ok
    with tempfile.TemporaryDirectory() as d:
        code = bytecode(CHECKED["loop"], True, d)
        if code.count(ADD) != 1:
            print("FAILED   the add in loop is not where it was")
            bad += 1
        else:
            changed = os.path.join(d, "changed.nfb")
            with open(changed, "wb") as f:
                f.write(code.replace(ADD, SUB))
            ok, out = check(CHECKED["loop"], True, changed)
            print(("FAILED   " if ok else "refused  ") + "loop with i - 1")
            bad += ok
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

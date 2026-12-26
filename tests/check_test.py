#!/usr/bin/env python3
"""Checks frc test: the test_ convention and the per-test report, the own.fahr single-test
fallback, a failing test, the main/test_ conflict, --json, --coverage with every change
caught and with a survivor, and the folder walk. Builds frc first. MFAHR is where microFahr's
nfas and mfrun are, and otherwise they are looked for next to this repository.

usage: check_test.py
"""
import json as J
import os
import re
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
bad = []


def run(*args):
    r = subprocess.run([LAUNCHER, "test", *args], capture_output=True, text=True, timeout=300)
    return r.returncode, r.stdout, r.stderr


check_frc.build()

# test_ functions: each is built with a generated main and run; all pass here.
code, out, err = run(os.path.join(ROOT, "tests", "vows_test.fahr"))
if code != 0:
    bad.append(f"test vows_test exited {code}: {out}{err}")
for want in ["test_clamp_saturates", "test_modulo_wraps", "4 of 4 tests passed"]:
    if want not in out:
        bad.append(f"test vows_test: missing {want!r}")
if "FAILED" in out:
    bad.append(f"test vows_test: a test failed:\n{out}")

# own.fahr has a main and no test_ functions: run as one test, and it passes.
code, out, err = run(os.path.join(ROOT, "tests", "own.fahr"))
if code != 0 or " ok" not in out:
    bad.append(f"test own.fahr: exit {code}, out {out!r}")

# A failing test: exit 1, the failing check number shown, the other test still ok.
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "f_test.fahr")
    open(f, "w").write(
        "ngc panic i64 test_ok() { ret 0; }\n"
        "ngc panic i64 test_bad() { if (2 + 2 != 5) { ret 7; } ret 0; }\n")
    code, out, err = run(f)
    if code != 1:
        bad.append(f"a failing test: exit {code}, want 1\n{out}")
    if "FAILED (returned 7)" not in out:
        bad.append(f"a failing test: no 'returned 7':\n{out}")
    if "test_ok" not in out:
        bad.append("a failing test: test_ok not reported")

# A test file must not also define main: the runner provides it.
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "m_test.fahr")
    open(f, "w").write("ngc panic i64 test_a() { ret 0; }\nngc panic i64 main() { ret 0; }\n")
    code, out, err = run(f)
    if code != 2 or "defines main" not in err:
        bad.append(f"main+test_ conflict: exit {code}, err {err!r}")

# --json: one object a test, with a status.
code, out, err = run(os.path.join(ROOT, "tests", "vows_test.fahr"), "--json")
objs = [J.loads(line) for line in out.splitlines() if line.strip()]
if len(objs) != 4 or any(o["status"] != "pass" for o in objs):
    bad.append(f"test --json: {out!r}")

# --coverage: every planted change is caught when the tests cover the code.
code, out, err = run(os.path.join(ROOT, "tests", "cover_test.fahr"), "--coverage")
if code != 0:
    bad.append(f"coverage cover_test: exit {code}:\n{out}{err}")
m = re.search(r"caught (\d+) of (\d+)", out)
if not m or m.group(1) != m.group(2) or m.group(1) == "0":
    bad.append(f"coverage cover_test: {out!r}")

# --coverage: a survivor when a branch is untested (sign's negative case here).
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "g_test.fahr")
    open(f, "w").write(
        "ngc panic i64 sign(panic i64 n) {\n"
        "    panic i64 m = n else { ret 0; };\n"
        "    if (m > 0) { ret 1; }\n"
        "    if (m < 0) { ret -1; }\n"
        "    ret 0;\n}\n"
        "ngc panic i64 test_pos() { panic i64 r = sign(5) else { ret 1; }; if (r != 1) { ret 1; } ret 0; }\n"
        "ngc panic i64 test_zero() { panic i64 r = sign(0) else { ret 1; }; if (r != 0) { ret 1; } ret 0; }\n")
    code, out, err = run(f, "--coverage")
    if code != 1 or "survived:" not in out:
        bad.append(f"coverage survivor: exit {code}, out:\n{out}")

# Folder mode: every *_test.fahr under a folder, each in turn. The committed fixtures pass.
code, out, err = run(os.path.join(ROOT, "tests"))
if code != 0:
    bad.append(f"test folder: exit {code}:\n{out}{err}")
if "vows_test.fahr" not in out or "cover_test.fahr" not in out:
    bad.append(f"test folder: a fixture was not run:\n{out}")

if bad:
    print("\n".join(bad))
    print(f"\n{len(bad)} problems")
    sys.exit(1)
print("frc test is right")

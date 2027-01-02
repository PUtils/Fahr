#!/usr/bin/env python3
"""Checks frc doc: the Markdown reference it makes of a file and of an interface, the
contracts it carries through, its --json, the --doc-comments trial, and that it refuses a
file that frc read refuses. Builds frc first.

usage: check_doc.py
"""
import json as J
import os
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
bad = []


def run(*args):
    r = subprocess.run([LAUNCHER, *args], capture_output=True, text=True, timeout=120)
    return r.returncode, r.stdout, r.stderr


check_frc.build()

# A file's reference names each function with its signature, and the labels it declares.
code, out, err = run("doc", os.path.join(ROOT, "examples", "sum_to.fahr"))
if code != 0:
    bad.append(f"doc sum_to exited {code}: {err}")
for want in ["### sum_to", "ngc panic i64 sum_to(i64 in 0..LIMIT n)", "### main",
             "## Constants", "@LIMIT (1000000)"]:
    if want not in out:
        bad.append(f"doc sum_to: missing {want!r}")

# Contracts come through, verbatim, as a bulleted list -- not folded into the signature.
code, out, err = run("doc", os.path.join(ROOT, "tests", "prove.fahr"))
for want in ["### larger", "ngc panic i64 larger(panic i64 a, panic i64 b)",
             "- `requires not (a is Undefined) and not (b is Undefined)`",
             "- `ensures ret >= a and ret >= b and (ret == a or ret == b)`"]:
    if want not in out:
        bad.append(f"doc prove: missing {want!r}")
if "larger(panic i64 a, panic i64 b) requires" in out:
    bad.append("doc prove: a contract is folded into the signature")

# An interface documents its public surface; a declaration with parameters is a function.
code, out, err = run("doc", os.path.join(ROOT, "examples", "modules", "geometry.ifahr"))
for want in ["### Shape", "struct Shape {", "panic i64 w;",
             "### area", "ngc panic i64 area(read Shape s)"]:
    if want not in out:
        bad.append(f"doc geometry.ifahr: missing {want!r}")

# A generic function is named without its type parameters.
code, out, err = run("doc", os.path.join(ROOT, "frc", "lib", "optional.ifahr"))
for want in ["### someOr", "ngc T someOr<T>(option<T> o, T fallback)", "### mapSome"]:
    if want not in out:
        bad.append(f"doc optional.ifahr: missing {want!r}")

# A function that throws is named by its own name, not by throws.
code, out, err = run("doc", os.path.join(ROOT, "tests", "doc_throws.ifahr"))
for want in ["### risky", "ngc throws(Oops) panic i64 risky(bool b)", "### riskier"]:
    if want not in out:
        bad.append(f"doc doc_throws.ifahr: missing {want!r}")
if "### throws" in out:
    bad.append("doc doc_throws.ifahr: a function is named throws")

# A global { } block is documented as one entry a global.
code, out, err = run("doc", os.path.join(ROOT, "examples", "life.fahr"))
for want in ["## Globals", "### a", "ngc panic u8[H][W] a;", "## Host capabilities", "### print"]:
    if want not in out:
        bad.append(f"doc life: missing {want!r}")

# --json: one object a declaration, parseable, with kind, name, signature and contracts.
code, out, err = run("doc", os.path.join(ROOT, "tests", "prove.fahr"), "--json")
objs = [J.loads(line) for line in out.splitlines() if line.strip()]
larger = [o for o in objs if o["name"] == "larger"]
if not larger:
    bad.append("doc --json: no object for larger")
else:
    o = larger[0]
    if o["kind"] != "function":
        bad.append(f"doc --json larger: kind {o['kind']}")
    if len(o["contracts"]) != 2:
        bad.append(f"doc --json larger: contracts {o['contracts']}")

# doc-comments: a /// block above a declaration, and //! for the file, are read by default
# and shown above the signature; --no-doc leaves them out. Checked on the committed fixture.
code, out, err = run("doc", os.path.join(ROOT, "tests", "vows_test.fahr"))
if "Adds a and b, saturating at the ends of clamp i16 rather than wrapping." not in out:
    bad.append("doc: the /// doc-comment on clamp_add is not shown")
if "Tests in the test_ style that `frc test` runs" not in out:
    bad.append("doc: the //! file doc-comment is not shown")
_, nodoc, _ = run("doc", os.path.join(ROOT, "tests", "vows_test.fahr"), "--no-doc")
if "saturating at the ends" in nodoc:
    bad.append("doc --no-doc: a doc-comment was still shown")

# A file frc read refuses, frc doc refuses too, with nothing on standard output.
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "bad.fahr")
    open(f, "w").write("ngc panic i64 f(( {\n")
    code, out, err = run("doc", f)
    if code == 0:
        bad.append("doc of a broken file did not fail")
    if out.strip():
        bad.append("doc of a broken file wrote to standard output")

if bad:
    print("\n".join(bad))
    print(f"\n{len(bad)} problems")
    sys.exit(1)
print("frc doc is right")

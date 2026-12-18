#!/usr/bin/env python3
"""Checks the language reference: every example on a docs/reference page does what the page says. An example marked fahr has to compile, and
one marked fahr-refused has to be refused. Each page has a description, is linked from the index, and its own links reach a page that exists.

The reference is written one tier at a time, so this does not yet require a page for every keyword, type and symbol, as microFahr's does once its
reference is whole. It checks the pages that are there.

usage: check_reference.py [MFC]    MFC is where mfc is, and otherwise it is looked for next to this repository, as check_frc.py does
"""
import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "docs", "reference")
FRC = os.path.join(ROOT, "build", "frc")
MFC = os.environ.get("MFC") or (sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "..", "microFahr", "build", "mfc"))
# frc's sources, in the order mfc takes them, as frc/sources.txt lists them for check_frc.py and frc update too.
FILES = [line[:-len(".mfahr")] for line in open(os.path.join(ROOT, "frc", "sources.txt")).read().split("\n") if line.endswith(".mfahr")]


def build():
    """Builds frc with mfc, as check_frc.py does, so the reference is checked against the compiler in this checkout."""
    subprocess.run([sys.executable, os.path.join(ROOT, "frc", "tables.py"), "--check"], check=True)
    os.makedirs(os.path.dirname(FRC), exist_ok=True)
    if os.path.exists(FRC):
        os.remove(FRC)  # macOS stops a program whose file was written over.
    subprocess.run([MFC] + [os.path.join(ROOT, "frc", f + ".mfahr") for f in FILES] + ["-o", FRC], check=True)


# frc reads a command, then the file's name, then its source, as check_frc.py drives it. check says nothing and exits 0 when a program is right,
# and exits 1 when it is refused.
def check(src):
    r = subprocess.run([FRC], input=f"check\na.fahr\n{src}\n".encode(), capture_output=True, timeout=300)
    return r.returncode, r.stdout.decode(errors="replace")


def main():
    if not os.path.exists(MFC):
        sys.exit(f"check_reference: mfc is not at {MFC}: build microFahr, or say where it is with MFC, so frc can be built")
    build()
    pages = {os.path.basename(p)[:-3] for p in glob.glob(os.path.join(REF, "*.md"))}
    with open(os.path.join(REF, "README.md"), encoding="utf8") as f:
        index = f.read()
    bad = []
    examples = 0
    for page in sorted(pages - {"README"}):
        if f"({page}.md)" not in index:
            bad.append(f"{page}.md is not linked from the index")
        with open(os.path.join(REF, page + ".md"), encoding="utf8") as f:
            text = f.read()
        if "## Description" not in text:
            bad.append(f"{page}.md has no Description")
        for link in re.findall(r"\]\(([\w-]+)\.md\)", text):
            if link not in pages:
                bad.append(f"{page}.md links to {link}.md, which does not exist")
        for kind, code in re.findall(r"```(fahr(?:-refused)?)\n(.*?)```", text, re.S):
            examples += 1
            status, out = check(code)
            if kind == "fahr" and status != 0:
                bad.append(f"{page}.md: its example does not compile: {out.strip()}")
            if kind == "fahr-refused" and status != 1:
                bad.append(f"{page}.md: its example should be refused, and exited {status}")
    if examples == 0:
        bad.append("no examples were found, so this checked nothing")
    if bad:
        print("FAIL reference:\n  " + "\n  ".join(bad))
        return 1
    print(f"PASS reference: {len(pages) - 1} pages, {examples} examples")
    return 0


if __name__ == "__main__":
    sys.exit(main())

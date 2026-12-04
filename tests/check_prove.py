#!/usr/bin/env python3
"""Tests frc prove. HOL4 has to prove every function in tests/prove.fahr, examples/sum_to.fahr and examples/count_low.fahr, and in tests/prove_bad.fahr only those that are right.
With what is proved, frc has no warnings left, and the program has to run.

usage: check_prove.py [--no-build]    HOLDIR is where HOL4 is. It takes a few minutes.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
FRC = os.path.join(ROOT, "frc", "frc")
RIGHT = {"helper", "main"}


def functions(src):
    return set(re.findall(r"(?m)^ngc .*?(\w+)\(", src))


def main():
    if "--no-build" not in sys.argv:
        check_frc.build()
    bad = []
    with tempfile.TemporaryDirectory() as d:
        for name in ("tests/prove", "examples/sum_to", "examples/count_low", "tests/prove_bad"):
            path = os.path.join(d, os.path.basename(name) + ".fahr")
            shutil.copy(os.path.join(ROOT, name + ".fahr"), path)
            with open(path, encoding="utf8") as f:
                want = functions(f.read())
            if name.endswith("bad"):
                want = RIGHT
            r = subprocess.run([FRC, "prove", path], capture_output=True, text=True, check=False)
            got = set(re.findall(r"(?m)^proved (\w+) :", r.stdout))
            print(r.stdout, end="", flush=True)
            if got != want or r.returncode != int(name.endswith("bad")):
                bad.append(f"{name}: proved {sorted(got)} and not {sorted(want)}, exit code {r.returncode}\n{r.stderr}")
            if name.endswith("bad"):
                continue
            r = subprocess.run([FRC, "build", path, "-o", path[:-5]], capture_output=True, text=True, check=False)
            if r.returncode or r.stderr or r.stdout:
                bad.append(f"{name}: after the proof, frc build gives {r.returncode} and {r.stdout}{r.stderr}")
            elif name == "tests/prove":
                code = subprocess.run([path[:-5]], check=False).returncode
                if code:
                    bad.append(f"{name}: its check number {code} fails")
                # A proof is about the file as it was.
                with open(path, "a", encoding="utf8") as f:
                    f.write("// changed\n")
                r = subprocess.run([FRC, "check", path], capture_output=True, text=True, check=False)
                if not r.returncode and "warning" not in r.stdout:
                    bad.append(f"{name}: what was proved about another version of the file is used")
    if bad:
        sys.exit("\n".join(bad))
    print("prove: HOL4 proves what is right, and nothing else")


if __name__ == "__main__":
    main()

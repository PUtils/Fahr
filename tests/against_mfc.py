#!/usr/bin/env python3
"""Compares frc's checker with microFahr's on microFahr's own tests and reference examples, each turned into Fahr: Fahr's words are added, and nothing else changes.
What microFahr takes, frc has to take, and what microFahr refuses, frc has to refuse, but for the differences listed here.

usage: against_mfc.py [-v]    microFahr is looked for next to this repository
"""
import glob
import importlib.util
import os
import re
import subprocess
import sys
import tempfile

import check_frc

MICRO = os.path.join(check_frc.ROOT, "..", "microFahr")
# What frc refuses and microFahr takes, by a part of what frc says, and why.
STRICTER = {
    "cannot compile this yet": "not in frc yet",
    "different overflow modes": "modes are mixed with no destination, which microFahr has no rule about",
    "uses it by its own name too": "a global is lent, and used by its own name",
    "writes it by its own name": "a global is lent to read, and written by its own name",
}
# What frc takes and microFahr refuses, by a part of what microFahr says, and why.
LOOSER = {
    "needs a main function": "a program with no main is a library",
    "main has to be": "main can have any signature",
    "only an unsigned type can be modulo": "every integer can have every mode",
    "a modulo type wraps, so it cannot also have a range": "a range can have a mode",
    "has no bitwise operators": "Fahr has bit operations",
    "this range does not fit in 'i8'": "a range can have its type's lowest number, as it has no Undefined",
    "a struct's fields start at 0": "only clearing such a struct is refused",
}
# The same by the program, where what is said would fit others too.
BY_PROGRAM = {
    "void f(modulo u8 a, u8 b) { u8 c = a + b; }": "the destination decides the mode, and here it is panic",
    "ret !a == b;": "! binds tighter in Fahr than in microFahr",
}


def to_fahr(src):
    """The same program with gc and ngc, and an overflow mode on each integer type: modulo where microFahr has it or keeps the low bits in a cast, and panic elsewhere."""
    number = r"\b([iu](?:8|16|32|64))\b"
    src = re.sub(r"\bas\s+" + number, lambda m: f"as {'panic' if m[1][0] == 'i' else 'modulo'} {m[1]}", src)
    src = re.sub(r"\(" + number + r"\)", lambda m: f"({'panic' if m[1][0] == 'i' else 'modulo'} {m[1]})", src)
    src = re.sub(r"(?<!modulo )(?<!panic )" + number + r"(?!\s+in\b)", r"panic \1", src)
    out, depth, start, in_global = [], 0, True, False
    for token in re.findall(r"//[^\n]*|/\*.*?\*/|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'|@[\w-]+\s*\(|[\w-]+|\s+|.", src, re.S):
        if token.startswith("@") and depth == 0:
            # A label goes on to the parenthesis that closes it.
            out.append(token)
            depth = 1
            start = False
            continue
        if depth == 0 or in_global and depth == 1:
            if start and re.match(r"\w", token) and token not in ("struct", "global", "host"):
                out.append("ngc ")
            if token.strip() and not token.startswith(("//", "/*")):
                start = False
            if token == "global":
                in_global = True
        out.append(token)
        if token in "{(":
            depth += 1
            start = token == "{" and in_global and depth == 1
        elif token in ")}":
            depth -= 1
            if depth == 0:
                start = token == "}" or out and "@" in "".join(out).rsplit("\n", 1)[-1]
                in_global = in_global and token != "}"
        elif token == ";" and (depth == 0 or in_global and depth == 1):
            start = True
    # microFahr does not ask whether a loop ends.
    return re.sub(r"(?<![\w-])(?<!unbound )(while|for)(?= ?\()", r"unbound \1", "".join(out))


def programs():
    spec = importlib.util.spec_from_file_location("micro_check", os.path.join(MICRO, "tests", "check.py"))
    micro = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(micro)
    for k, src in enumerate(micro.ACCEPTED):
        yield f"check.py, accepted {k + 1}", src + micro.MAIN if "main()" not in src else src
    for k, case in enumerate(micro.REFUSED):
        src = case[0] if isinstance(case, (tuple, list)) else case
        yield f"check.py, refused {k + 1}", src + micro.MAIN if "main()" not in src else src
    for path in sorted(glob.glob(os.path.join(MICRO, "docs", "reference", "*.md"))):
        with open(path, encoding="utf8") as f:
            for k, src in enumerate(re.findall(r"```fahr(?:-refused)?\n(.*?)```", f.read(), re.S)):
                yield f"{os.path.basename(path)}, example {k + 1}", src


def main():
    verbose = "-v" in sys.argv
    check_frc.build()
    same, known, bad = 0, {}, []
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "a.mfahr")
        for name, src in programs():
            with open(path, "w", encoding="utf8") as f:
                f.write(src)
            micro = subprocess.run([check_frc.MFC, "--check", path], capture_output=True, text=True, check=False)
            fahr = to_fahr(src)
            status, out = check_frc.run("check", "a.fahr", fahr)
            if (micro.returncode == 0) == (status == 0):
                same += 1
                if verbose and status:
                    print(f"{name}\n  mfc: {micro.stderr.splitlines()[0].split('error: ')[-1]}\n  frc: {out.strip().split('error: ')[-1]}")
                continue
            why = next((w for part, w in (STRICTER if status else LOOSER).items() if part in (out if status else micro.stderr)), None)
            why = why or next((w for part, w in BY_PROGRAM.items() if part in src), None)
            if why:
                known[why] = known.get(why, 0) + 1
            else:
                bad.append(f"{name}: microFahr {'takes' if micro.returncode == 0 else 'refuses'} it, and frc does not agree\n  mfc: {micro.stderr.strip()[:200]}\n  frc: {out.strip()[:300]}\n{fahr.strip()}")
    if bad:
        sys.exit("\n\n".join(bad) + f"\n\n{len(bad)} differ, {same} are the same, {known}")
    print(f"against microFahr: {same} programs with the same verdict, and " + ", ".join(f"{n} differ as they should ({w})" for w, n in known.items()))


if __name__ == "__main__":
    main()

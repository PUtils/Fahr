#!/usr/bin/env python3
"""Checks how frc writes errors and warnings. frc has to be built: run check_frc.py first.

- frc/reports.txt: each page it names is there, with the part named, and each fix is one that fix.awk has.
- Each message that frc gives for the programs in check_frc.py's tables has an entry of its own in reports.txt.
- The long form, --concise, --pedantic, report in fahr.config with its log, and frc fix, run through the launcher on small projects.

usage: check_reports.py
"""
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tests"))
from check_frc import CASES, CONTRACTS, OPTIONS, PROOFS, TOLD, WRONG  # noqa: E402

FRC = os.path.join(ROOT, "build", "frc")
LAUNCHER = os.path.join(ROOT, "frc", "frc")
TABLE = os.path.join(ROOT, "frc", "reports.txt")


def entries():
    """Each entry's whens, and the rest of its lines."""
    out, last = [], None
    for line in open(TABLE, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            last = None if line.startswith("#") or not line else last
            continue
        word, _, rest = line.partition(" ")
        if word == "when":
            if last != "when":
                out.append({"when": [], "lines": []})
            out[-1]["when"].append(rest)
        else:
            out[-1]["lines"].append((word, rest))
        last = word
    return out


def slug(heading):
    return re.sub(r"[^\w\- ]", "", heading.strip().lower()).replace(" ", "-")


def check_table(bad):
    fixes = set(re.findall(r'action == "([\w-]+)"', open(os.path.join(ROOT, "frc", "fix.awk")).read()))
    words = {"cut", "lead", "because", "fix", "config", "do", "ignore", "see"}
    for e in entries():
        name = e["when"][0]
        for word, rest in e["lines"]:
            if word not in words:
                bad.append(f"reports.txt, {name!r}: no such line: {word}")
            if word == "fix" and rest not in fixes:
                bad.append(f"reports.txt, {name!r}: fix.awk has no {rest}")
            if word in ("cut", "lead") and not re.fullmatch(r'"[^"]+"', rest):
                bad.append(f"reports.txt, {name!r}: {word} is in quotes")
            if word == "see":
                label, _, target = rest.partition(" = ")
                path, _, part = target.partition("#")
                full = os.path.join(ROOT, path)
                if not label or not os.path.isfile(full):
                    bad.append(f"reports.txt, {name!r}: no such page: {target}")
                elif part and part not in {slug(h) for h in re.findall(r"(?m)^#+ (.*)$", open(full, encoding="utf-8").read())}:
                    bad.append(f"reports.txt, {name!r}: {path} has no part {part}")
        if not any(w == "see" for w, _ in e["lines"]) or not any(w == "because" for w, _ in e["lines"]):
            bad.append(f"reports.txt, {name!r}: needs because and see")


def run(command, name, src):
    r = subprocess.run([FRC], input=f"{command}\n{name}\n".encode() + src.encode(), capture_output=True, timeout=300)
    return r.stdout.decode(errors="replace")


def check_messages(bad):
    whens = [(w, i) for i, e in enumerate(entries()) for w in e["when"]]
    outs = [run("read", "a.fahr", code + "\n") for code in TOLD]
    outs += [run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n") for code in [*WRONG, *PROOFS, *CONTRACTS]]
    outs += [run(f"options {name}", "fahr.config", config + "\n") for config, name, _ in OPTIONS]
    outs += [run(f"check {options}", "a.fahr", code.replace("$", "ngc void f() {") + "\n") for options, code, _ in CASES]
    seen = set()
    for out in outs:
        for m in re.finditer(r"(?m)^.*?:\d+:\d+: (?:error|warning): (.*)$", out):
            text = m[1]
            if not any(w in text for w, _ in whens):
                bad.append(f"no entry in reports.txt for: {text}")
            seen.add(next((i for w, i in whens if w in text), None))
    return len(seen)


def launch(cwd, *args, stdin=""):
    r = subprocess.run([LAUNCHER, *args], cwd=cwd, input=stdin, capture_output=True, text=True, timeout=300)
    return r.returncode, r.stdout, r.stderr


INDEX = """line 3 in idx.fahr has an error!
-------------------
3 \tpanic u8[3] a = 0; a[3] = 1;
  \t                     ^
-------------------
The reason is, that this is outside the array, whose length is 3. An index is inside its array on every run, so that no read or write goes past its end, and here it is a number that is past it.
-------------------
What you can do:

* Use an index from 0 to one less than the length, or make the array longer
* Using reference for: lists and maps (docs/design.md#lists-and-maps), what frc proves (frc/README.md#what-it-checks)
"""

CAST = """line 3 in sub/cast.fahr has an error!
-------------------
3     panic i32 b = a;
                    ^
-------------------
The reason is, that this is panic i64, and goes to panic i32. Fahr never changes a number's type unless the program says so, as a quiet change can lose part of the number.
-------------------
What you can do:

* You can try to fix it using fahr compiler fixer: frc fix sub/cast.fahr
* Cast it with as
* Using reference for: number widths (docs/design.md#number-widths), sizes and casts (docs/design.md#sizes-bit-casts-and-no-unions)
"""

NO_MAIN = """line 1 in none.fahr has a warning
-------------------
1 ngc void f() { }
  ^^^
-------------------
The reason is, that there is no main, which is where a program starts, so this one does nothing. frc builds a program from the file it is given, and the program starts at main, unless fahr.config names another place.
-------------------
What you can do:

* {config}entry("file.fahr", start); names another place to start
* {last}
* Using reference for: the entry point (docs/design.md#the-entry-point), defaults (docs/default.md)
"""
IGNORE = "Ignore it, with consideration of whether this file is meant to be a program: a file of functions for other files needs no main"
PEDANTIC = "Not using --pedantic, or leaving this file out of pedantic in fahr.config"

OPTION = """line 2 in ../fahr.config has an error!
-------------------
2 report short;
  ^^^^^^
-------------------
The reason is, that this option is already stated above. Each option is stated once, so that the config never says two things about one option.
-------------------
What you can do:

* Take out one of the two
* Using reference for: the project config (docs/design.md#the-project-config), fahr.config (docs/grammar.md#fahrconfig)
"""

# frc fix: the file, what it has, what it has after frc fix --write, and whether there was a fix
FIXES = [
    ("semi.fahr", "ngc void main() {\n    panic i64 a = 1 // one\n    panic i64 b = 2;\n}\n", "ngc void main() {\n    panic i64 a = 1; // one\n    panic i64 b = 2;\n}\n", True),
    ("brace.fahr", "ngc void main() {\n    panic i64 a = 1;\n", "ngc void main() {\n    panic i64 a = 1;\n}\n", True),
    ("word.fahr", "ngc ngc void main() { }\n", "ngc void main() { }\n", True),
    ("cast.fahr", "ngc void main() { panic i64 a = 1; panic i32 b = a; }\n", "ngc void main() { panic i64 a = 1; panic i32 b = a as i32; }\n", True),
    ("cast2.fahr", "ngc void main() { panic i64 a = 1; panic i32 b = a + a; }\n", None, False),
    ("plus.fahr", "ngc void main() { panic i64 a = 1 +; }\n", None, False),
    ("ok.fahr", "ngc void main() { }\n", None, True),
]


def check_launcher(bad):
    def same(what, got, want):
        if got != want:
            bad.append(f"{what}: gives\n{got}\nand not\n{want}")

    with tempfile.TemporaryDirectory() as d:
        def write(name, text):
            os.makedirs(os.path.dirname(os.path.join(d, name)), exist_ok=True)
            with open(os.path.join(d, name), "w") as f:
                f.write(text)

        write("idx.fahr", "ngc void main() {\n\tpanic u8 x = 0;\n\tpanic u8[3] a = 0; a[3] = 1;\n}\n")
        same("frc check, long", launch(d, "check", "idx.fahr"), (1, INDEX, ""))
        same("frc check --concise", launch(d, "check", "--concise", "idx.fahr"), (1, "idx.fahr:3:23: error: this is outside the array, whose length is 3\n", ""))
        write("none.fahr", "ngc void f() { }\n")
        status, out, err = launch(d, "asm", "none.fahr")
        same("a warning", (status, err), (0, NO_MAIN.replace("{config}", "Add a fahr.config next to the project's files: ").replace("{last}", IGNORE)))
        status, out, err = launch(d, "asm", "--pedantic", "none.fahr")
        same("a warning under --pedantic", (status, out), (1, NO_MAIN.replace("{config}", "Add a fahr.config next to the project's files: ").replace("{last}", PEDANTIC)
                                                         .replace("has a warning", "has an error!")))

        # A project with a config, and a file below it.
        write("p/fahr.config", 'report long "logs" "frc.log";\n')
        write("p/sub/cast.fahr", "ngc void main() {\n    panic i64 a = 1;\n    panic i32 b = a;\n}\n")
        same("frc check, in a project", launch(os.path.join(d, "p"), "check", "sub/cast.fahr"), (1, CAST, ""))
        launch(os.path.join(d, "p"), "check", "sub/cast.fahr")
        launch(os.path.join(d, "p"), "check", "--concise", "sub/cast.fahr")
        logs = os.path.join(d, "p", "logs")
        same("the logs", sorted(os.listdir(logs)), ["frc-1.log", "frc-2.log", "frc.log"])
        same("a log", open(os.path.join(logs, "frc.log")).read(), CAST)
        same("a short log", open(os.path.join(logs, "frc-2.log")).read(), "sub/cast.fahr:3:19: error: this is panic i64, and goes to panic i32. Cast it with as\n")
        write("p/fahr.config", "report short;\n")
        same("report short;", launch(os.path.join(d, "p", "sub"), "check", "cast.fahr")[:2], (1, "cast.fahr:3:19: error: this is panic i64, and goes to panic i32. Cast it with as\n"))
        write("p/fahr.config", "report long;\nreport short;\n")
        same("an error in fahr.config", launch(os.path.join(d, "p", "sub"), "check", "cast.fahr"), (1, "", OPTION))

        for name, before, after, fixed in FIXES:
            write(name, before)
            status, out, err = launch(d, "fix", name)
            same(f"frc fix {name}, without --write", open(os.path.join(d, name)).read(), before)
            status, out, err = launch(d, "fix", name, "--write")
            if not fixed:
                same(f"frc fix {name}", (status, open(os.path.join(d, name)).read()), (1, before))
                if "there is no fix for this here yet" not in err or "has an error!" not in err:
                    bad.append(f"frc fix {name}: says {err!r}")
            else:
                same(f"frc fix {name}", (status, open(os.path.join(d, name)).read()), (0, after or before))
        write("q/fahr.config", 'recursion enable file function { "r.fahr"; }\nrecursion enable file all { "b.fahr"; "r.fahr"; }\n')
        write("q/r.fahr", "ngc void f() {\n    f();\n}\nngc void main() { }\n")
        launch(os.path.join(d, "q"), "fix", "r.fahr", "--write")
        same("frc fix, in fahr.config", open(os.path.join(d, "q", "fahr.config")).read(), 'recursion enable file function { "r.fahr"; }\nrecursion enable file all { "b.fahr"; }\n')
        launch(os.path.join(d, "q"), "fix", "r.fahr", "--write")
        same("frc fix, recursive", open(os.path.join(d, "q", "r.fahr")).read(), "recursive ngc void f() {\n    f();\n}\nngc void main() { }\n")


def main():
    if not os.path.exists(FRC):
        sys.exit("frc is not built: run check_frc.py first")
    bad = []
    check_table(bad)
    used = check_messages(bad)
    check_launcher(bad)
    if bad:
        sys.exit("\n".join(bad[:20] + [f"{len(bad)} are wrong"]))
    print(f"reports: {len(entries())} entries, {used} of them used by the tests' messages, and the long form, --concise, --pedantic, the log and frc fix")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Checks how frc writes errors and warnings. frc has to be built: run check_frc.py first.

- frc/reports.txt: each page it names is there, with the part named, and each fix and choice is one that fixes.awk has.
- Each message that frc gives for the programs in check_frc.py's tables has an entry of its own in reports.txt.
- The long form, --concise, --pedantic, report in fahr.config with its log, and frc fix with its choices, run through the launcher on small
  projects, with misspelled names and words, files with carriage returns or no last newline, and files that cannot be written.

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
    fixes = set(re.findall(r'action == "([\w-]+)"', open(os.path.join(ROOT, "frc", "fixes.awk")).read()))
    words = {"cut", "lead", "because", "fix", "choose", "suggest", "first", "config", "do", "ignore", "see"}
    for e in entries():
        name = e["when"][0]
        for word, rest in e["lines"]:
            if word not in words:
                bad.append(f"reports.txt, {name!r}: no such line: {word}")
            if word == "fix" and rest.split(" ")[0] not in fixes:
                bad.append(f"reports.txt, {name!r}: fixes.awk has no {rest}")
            if word == "choose" and (" = " not in rest or rest.split(" ")[0] not in fixes or not rest.partition(" = ")[2]):
                bad.append(f"reports.txt, {name!r}: a choice is an action of fixes.awk, = and what it does: {rest}")
            if word == "suggest" and rest not in ("names", "words") or word == "first" and rest:
                bad.append(f"reports.txt, {name!r}: {word} {rest}")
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

* You can try to fix it using fahr compiler fixer: frc fix sub/cast.fahr, which writes:
      3 |     panic i32 b = a as i32;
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
1 report long;
  ------ first here
2 report short;
  ^^^^^^
-------------------
The reason is, that this option is already stated above. Each option is stated once, so that the config never says two things about one option.
-------------------
What you can do:

* Take out one of the two
* Using reference for: the project config (docs/design.md#the-project-config), fahr.config (docs/grammar.md#fahrconfig)
"""

TAKEN = """line 3 in taken.fahr has an error!
-------------------
2     panic i64 a = 1;
                - first here
3     panic i64 a = 2;
                ^
-------------------
The reason is, that this name is already taken: a. A name means one thing where it is seen, so a reader never has to work out which of two is meant.
-------------------
What you can do:

* Give one of the two another name
* Using reference for: names and returns (docs/design.md#names-and-returns)
"""

TYPO = """line 2 in typo.fahr has an error!
-------------------
2     pnaic i64 x = 1;
            ^^^
-------------------
The reason is, that frc expected [ here, not i64. pnaic is no word of Fahr, and looks like panic, so frc took it for a name, and what follows a name here does not fit.
-------------------
What you can do:

* You can try to fix it using fahr compiler fixer: frc fix typo.fahr --pick N, with one of these:
    1. write panic in place of pnaic
      2 |     panic i64 x = 1;
* Compare the line with the rule for what you meant to write
* Using reference for: the grammar (docs/grammar.md#reading-the-rules), keywords and statements (docs/reference/README.md#keywords-and-statements)
"""

NAME = """line 3 in name.fahr has an error!
-------------------
3     cuont = 2;
      ^^^^^
-------------------
The reason is, that this name is not declared: cuont. Each name is declared before it is used, so that a misspelled name is found when the program is compiled and not when it runs.
-------------------
What you can do:

* You can try to fix it using fahr compiler fixer: frc fix name.fahr --pick N, with one of these:
    1. write count, which is on line 2
      3 |     count = 2;
* Declare it above, or check its spelling. A variable declared inside braces is known only inside them
* Using reference for: names and returns (docs/design.md#names-and-returns), a program (docs/grammar.md#a-program)
"""

# Carets under the whole expression, on one line and on several
SPAN = """3     panic i32 b = a + a * 2;
                    ^^^^^^^^^
"""
LINES = """3     q[1 +
        ^^^
4       2 +
        ^^^
  ...
7       5] = 1;
        ^
"""

# frc fix: the file, what it has, what it has after frc fix --write, and whether there was a fix
FIXES = [
    ("semi.fahr", "ngc void main() {\n    panic i64 a = 1 // one\n    panic i64 b = 2;\n}\n", "ngc void main() {\n    panic i64 a = 1; // one\n    panic i64 b = 2;\n}\n", True),
    ("brace.fahr", "ngc void main() {\n    panic i64 a = 1;\n", "ngc void main() {\n    panic i64 a = 1;\n}\n", True),
    ("word.fahr", "ngc ngc void main() { }\n", "ngc void main() { }\n", True),
    ("cast.fahr", "ngc void main() { panic i64 a = 1; panic i32 b = a; }\n", "ngc void main() { panic i64 a = 1; panic i32 b = a as i32; }\n", True),
    ("cast2.fahr", "ngc void main() { panic i64 a = 1; panic i32 b = a + a; }\n", "ngc void main() { panic i64 a = 1; panic i32 b = (a + a) as i32; }\n", True),
    ("cast3.fahr", "ngc void main() { panic i64 a = 1; panic i32 b = (a + a); }\n", "ngc void main() { panic i64 a = 1; panic i32 b = (a + a) as i32; }\n", True),
    ("plus.fahr", "ngc void main() { panic i64 a = 1 +; }\n", None, False),
    ("ok.fahr", "ngc void main() { }\n", None, True),
    ("braces.fahr", "ngc void main() {\n    if (true) ret;\n}\n", "ngc void main() {\n    if (true) { ret; }\n}\n", True),
    ("chain.fahr", "ngc void main() {\n    panic i64 a = 2;\n    bool b = 1 < a < 3;\n}\n", "ngc void main() {\n    panic i64 a = 2;\n    bool b = 1 < a and a < 3;\n}\n", True),
    ("crlf.fahr", "ngc void main() {\r\n    panic i64 a = 1\r\n}\r\n", "ngc void main() {\r\n    panic i64 a = 1;\r\n}\r\n", True),
    ("nonl.fahr", "ngc void main() {\n    panic i64 a = 1\n}", "ngc void main() {\n    panic i64 a = 1;\n}", True),    ("never.fahr", "ngc void main() {\n    panic u8 a = 1 else { ret; };\n}\n", "ngc void main() {\n    panic u8 a = 1;\n}\n", True),
]

# frc fix --pick: the file, what it has, the choice, what it has after, and what the list of choices has
PICKS = [
    ("mode.fahr", "ngc void main() {\n    i64 x = 3;\n}\n", 2, "ngc void main() {\n    clamp i64 x = 3;\n}\n", "5. wassertive: as assertive"),
    ("memory.fahr", "void main() { }\n", 1, "ngc void main() { }\n", "2. gc: a collector frees it"),
    ("typo.fahr", "ngc void main() {\n    whlie (true) { }\n}\n", 1, "ngc void main() {\n    while (true) { }\n}\n", "1. write while in place of whlie"),
    ("name.fahr", "ngc void main() {\n    panic i64 count = 1;\n    cuont = 2;\n}\n", 1, "ngc void main() {\n    panic i64 count = 1;\n    count = 2;\n}\n",
     "1. write count, which is on line 2"),
    ("void.fahr", "ngc void main() {\n    ret 1;\n}\n", 1, "ngc void main() {\n    ret;\n}\n", "1. take out the value"),
    ("cond.fahr", "ngc void main() {\n    panic i64 x = 1;\n    if (x) { }\n}\n", 1, "ngc void main() {\n    panic i64 x = 1;\n    if (x != 0) { }\n}\n", "1. compare it with 0"),    ("range.fahr", "ngc void f(i64 in 0..10 a) {\n    a = a + 1;\n}\n", 1, "ngc void f(i64 in 0..10 a) {\n    if (not (a in -1..9)) { ret; }\n    a = a + 1;\n}\n",
     "1. leave the function first where it is outside the range"),
    ("index.fahr", "ngc void f(panic i64 i) {\n    panic u8[10] a = 0;\n    if (i is Undefined) { ret; }\n    a[i] = 1;\n}\n", 1,
     "ngc void f(panic i64 i) {\n    panic u8[10] a = 0;\n    if (i is Undefined) { ret; }\n    if (not (i in 0..10)) { ret; }\n    a[i] = 1;\n}\n",
     "2. leave the function first where it is Undefined or outside the array"),
    ("undef.fahr", "ngc void f(panic i64 d) {\n    panic i64 x = 10 / d;\n}\n", 1,
     "ngc void f(panic i64 d) {\n    if (d is Undefined) { ret; }\n    panic i64 x = 10 / d;\n}\n",
     "1. leave the function first where it is Undefined (frc then says: this divisor is not proved to be other than 0"),
    ("divisor.fahr", "ngc void f(panic i64 d) {\n    if (d is Undefined) { ret; }\n    panic i64 x = 10 / d;\n}\n", 2,
     "ngc void f(panic i64 d) {\n    if (d is Undefined) { ret; }\n    if (d is Undefined or d <= 0) { ret; }\n    panic i64 x = 10 / d;\n}\n",
     "1. leave the function first where it is not above 0"),
    ("sides.fahr", "ngc void main() {\n    panic i64 a = 1;\n    panic u8 b = 2;\n    bool c = a < b;\n}\n", 1,
     "ngc void main() {\n    panic i64 a = 1;\n    panic u8 b = 2;\n    bool c = a < b as i64;\n}\n", "2. cast the first to the type of the second"),
    ("lent.fahr", "ngc void g(read panic i64 a) {\n    a = 2;\n}\n", 1, "ngc void g(edit panic i64 a) {\n    a = 2;\n}\n", "1. lend it to edit"),
    ("first.fahr", "ngc void f(bool c) {\n    panic i64 x;\n    if (c) { x = 1; }\n    panic i64 y = x;\n}\n", 1,
     "ngc void f(bool c) {\n    panic i64 x = 0;\n    if (c) { x = 1; }\n    panic i64 y = x;\n}\n", "1. give it a first value where it is declared"),
    ("open.fahr", "ngc void main() {\n    panic u8 c = \"ab;\n}\n", 1, "ngc void main() {\n    panic u8 c = \"ab\";\n}\n", "1. close it at the end of the line (frc then says:"),
]

SYNTAX = """syntax.fahr:3:5: error: expected ; here, not if
syntax.fahr:4:20: error: expected err here, not }
syntax.fahr:8:25: error: expected ) here, not ;
"""

# Several errors in one run: the error is blanked out and frc is asked again, and what only follows from it is not said.
MANY = """many.fahr:3:5: error: this name is not declared: cuont
many.fahr:5:7: error: this is outside the array, whose length is 3
many.fahr:6:5: error: this does not say what happens to a number that does not fit: write panic, clamp, modulo, assertive or wassertive in front of i64, or a range after it
many.fahr:7:19: error: this is panic i64, and goes to panic i32. Cast it with as
many.fahr:11:30: error: this name is already taken here
many.fahr:16:9: error: this is a number, and goes to bool
"""


def check_launcher(bad):
    def read(name):
        with open(os.path.join(d, name), newline="") as f:
            return f.read()

    def same(what, got, want):
        if got != want:
            bad.append(f"{what}: gives\n{got}\nand not\n{want}")

    with tempfile.TemporaryDirectory() as d:
        def write(name, text):
            os.makedirs(os.path.dirname(os.path.join(d, name)), exist_ok=True)
            with open(os.path.join(d, name), "w", newline="") as f:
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
            same(f"frc fix {name}, without --write", read(name), before)
            status, out, err = launch(d, "fix", name, "--write")
            if not fixed:
                same(f"frc fix {name}", (status, read(name)), (1, before))
                if "there is no fix for this here yet" not in err or "has an error!" not in err:
                    bad.append(f"frc fix {name}: says {err!r}")
            else:
                same(f"frc fix {name}", (status, read(name)), (0, after or before))
        write("taken.fahr", "ngc void main() {\n    panic i64 a = 1;\n    panic i64 a = 2;\n}\n")
        same("the place where a name is first", launch(d, "check", "taken.fahr"), (1, TAKEN, ""))
        write("typo.fahr", "ngc void main() {\n    pnaic i64 x = 1;\n}\n")
        same("a misspelled word", launch(d, "check", "typo.fahr"), (1, TYPO, ""))
        write("name.fahr", "ngc void main() {\n    panic i64 count = 1;\n    cuont = 2;\n}\n")
        same("a misspelled name", launch(d, "check", "name.fahr"), (1, NAME, ""))
        write("span.fahr", "ngc void main() {\n    panic i64 a = 1;\n    panic i32 b = a + a * 2;\n}\n")
        status, out, err = launch(d, "check", "span.fahr")
        same("carets under an expression", "\n".join(out.splitlines()[2:4]) + "\n", SPAN)
        same("an expression, --concise", launch(d, "check", "--concise", "span.fahr")[1], "span.fahr:3:19: error: this is panic i64, and goes to panic i32. Cast it with as\n")
        write("lines.fahr", "ngc void main() {\n    panic u8[3] q = 0;\n    q[1 +\n      2 +\n      3 +\n      4 +\n      5] = 1;\n}\n")
        status, out, err = launch(d, "check", "lines.fahr")
        same("carets over lines", "\n".join(out.splitlines()[2:9]) + "\n", LINES)
        for name, before, pick, after, listed in PICKS:
            write(name, before)
            status, out, err = launch(d, "fix", name)
            if status or listed not in out or read(name) != before:
                bad.append(f"frc fix {name}: lists {out!r}{err!r}, without {listed!r}")
            status, out, err = launch(d, "fix", name, "--pick", str(pick), "--write")
            same(f"frc fix {name} --pick {pick}", (status, read(name)), (0, after))
        write("many.fahr", "ngc void main() {\n    panic i64 count = 1;\n    cuont = 2;\n    panic u8[3] q = 0;\n    q[3] = 1;\n    i64 x = 3;\n"
              "    panic i32 b = count + 1;\n    x = 4;\n}\n\nngc void f(panic i64 a, bool a) {\n    a = 1;\n}\n\nngc bool g() {\n    ret 1;\n}\n")
        same("several errors", launch(d, "check", "--concise", "many.fahr"), (1, MANY, ""))
        same("--first", launch(d, "check", "--concise", "--first", "many.fahr"), (1, MANY.splitlines(True)[2], ""))
        status, out, err = launch(d, "check", "many.fahr")
        same("several errors, long", (status, out.count("has an error!"), out.splitlines()[-1]), (1, 6, "many.fahr has 6 errors"))
        write("proofs.fahr", "ngc i64 in 0..10 g(panic i64 x)\n    ensures ret < 10\n{\n    panic u8[3] q = 0;\n    q[3] = 1;\n    ret 5;\n}\n\n"
              "ngc void main() {\n    panic u8[3] a = 0;\n    a[3] = 1;\n    a[4] = 2;\n    panic u8[10] b = 0;\n    b[g(1)] = 1;\n}\n")
        same("several errors in proofs", launch(d, "check", "--concise", "proofs.fahr"), (1, "".join(
            f"proofs.fahr:{n}:7: error: this is outside the array, whose length is 3\n" for n in (5, 11, 12)), ""))
        write("syntax.fahr", "ngc void main() {\n    panic i64 a = 1\n    if (a == 1) a = 2;\n    whlie (true) { }\n}\n\nngc void h() {\n    panic i64 z = (1 + 2;\n}\n")
        same("several mistakes in how a file is written", launch(d, "check", "--concise", "syntax.fahr"), (1, SYNTAX, ""))

        # A whole project: from a folder below the one with fahr.config, with no file named.
        write("w/fahr.config", "report long;\n")
        write("w/many.fahr", read("many.fahr"))
        write("w/sub/syntax.fahr", read("syntax.fahr"))
        write("w/sub/ok.fahr", "ngc void main() { }\n")
        write("w/.hidden/bad.fahr", "ngc ngc void main() { }\n")
        write("w/build/bad.fahr", "ngc ngc void main() { }\n")
        status, out, err = launch(os.path.join(d, "w", "sub"), "check", "--concise")
        want = "".join("../" + line + "\n" for line in MANY.splitlines()) + SYNTAX.replace("syntax.fahr", "../sub/syntax.fahr")
        same("frc check on a project", (status, out, err), (1, want, ""))
        status, out, err = launch(d, "check", "w")
        same("frc check FOLDER, long", (status, out.splitlines()[-1]), (1, "the project has 9 errors, in 2 of its 3 files"))
        write("w/fahr.config", "report long;\nreport long;\n")
        status, out, err = launch(os.path.join(d, "w"), "check", "--concise")
        same("a project whose fahr.config has an error", (status, out.count(": error: "), "many.fahr" in out), (1, 1, False))
        write("mode.fahr", "ngc void main() {\n    i64 x = 3;\n}\n")
        same("a choice that is not there", launch(d, "fix", "mode.fahr", "--pick", "9"), (2, "", "frc fix: there is no choice 9: there are 5\n"))
        same("--pick 0", launch(d, "fix", "mode.fahr", "--pick", "0")[0], 2)
        write("all.fahr", "ngc void main() {\n    panic i64 a = 1\n    if (a == 1) a = 2;\n    bool b = 1 < a < 3;\n    panic i32 c = a;\n")
        status, out, err = launch(d, "fix", "all.fahr", "--all")
        same("frc fix --all", (status, read("all.fahr"), out.splitlines()[-1]),
             (0, "ngc void main() {\n    panic i64 a = 1;\n    if (a == 1) { a = 2; }\n    bool b = 1 < a and a < 3;\n    panic i32 c = a as i32;\n}\n",
              "frc fix: 5 fixed, and all.fahr has no errors now"))
        write("ro.fahr", "ngc void main() {\n    panic i64 a = 1\n}\n")
        os.chmod(os.path.join(d, "ro.fahr"), 0o444)
        status, out, err = launch(d, "fix", "ro.fahr", "--write")
        same("frc fix on a file that cannot be written", (status, err.splitlines()[-1]), (1, "frc fix: ro.fahr cannot be written, so frc fix cannot change it"))
        write("q/fahr.config", 'recursion enable file function { "r.fahr"; }\nrecursion enable file all { "b.fahr"; "r.fahr"; }\n')
        write("q/r.fahr", "ngc void f() {\n    f();\n}\nngc void main() { }\n")
        launch(os.path.join(d, "q"), "fix", "r.fahr", "--write")
        same("frc fix, in fahr.config", read("q/fahr.config"), 'recursion enable file function { "r.fahr"; }\nrecursion enable file all { "b.fahr"; }\n')
        launch(os.path.join(d, "q"), "fix", "r.fahr", "--write")
        same("frc fix, recursive", read("q/r.fahr"), "recursive ngc void f() {\n    f();\n}\nngc void main() { }\n")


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

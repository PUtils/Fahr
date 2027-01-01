#!/usr/bin/env python3
"""Checks frc's reader. Builds frc with mfc, and compares the tree it makes of each example in docs/grammar.md, each program in examples/ and programs made up from
the rules with the tree check_grammar.py's parser finds. frc has to refuse each example marked as refused, at the same token.

usage: check_frc.py [--random N] [--seed S]    MFC is where mfc is, and otherwise it is looked for next to this repository
"""
import glob
import hashlib
import json
import os
import random
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

import check_grammar as grammar
from config_cases import CASES, OPTIONS
from contract_cases import CONTRACTS
from proof_cases import PROOFS

ROOT = grammar.ROOT
sys.path.insert(0, os.path.join(ROOT, "frc"))
MFC = os.environ.get("MFC", os.path.join(ROOT, "..", "microFahr", "build", "mfc"))
FRC = os.path.join(ROOT, "build", "frc")
# frc's sources, in the order mfc takes them, as frc/sources.txt lists them for frc update too
FILES = [line[:-len(".mfahr")] for line in open(os.path.join(ROOT, "frc", "sources.txt")).read().split("\n") if line.endswith(".mfahr")]
NAMES = {"fahr": "a.fahr", "ifahr": "a.ifahr", "fahr-config": "fahr.config"}


# Programs with a str that has a most (docs/reference/most.md), built and run below.
MOST = {
    'm1': 'ngc str stars(i64 in 0..100 n) {\n    str out = "" most 8;\n    for (i64 in 0..100 i = 0; i < n; i++) {\n        out = keep(out + "*") else { ret out; };\n    }\n    ret out;\n}\n\nngc panic i64 main() {\n    str few = stars(3);\n    str many = stars(20);\n    panic i64 r = few.len + many.len * 10;\n    if (r is Undefined) { ret 0; }\n    ret r;\n}\n',
    'm2': 'ngc panic i64 main() {\n    str out = "" most 4;\n    str p = "abc";\n    out = out + p;\n    ret out.len;\n}\n',
    'm3': 'ngc panic i64 main() {\n    str out = "ab" most 4 else { ret 1; };\n    ret out.len;\n}\n',
    'm4': 'ngc panic i64 main() {\n    panic i64 most = 3;\n    str a = "hello" most 3 else { ret most; };\n    ret a.len;\n}\n',
    'm5': 'ngc panic i64 main() {\n    panic i64 x = 1 most 3;\n    ret x;\n}\n',
    'm6': 'ngc panic i64 two(read str t) {\n    str s = "" most 2;\n    s = keep(s + t) skip;\n    ret s.len;\n}\nngc panic i64 main() {\n    panic i64 a = two("ab");\n    panic i64 b = two("abc");\n    if (a is Undefined) { ret 1; }\n    if (not (b is Undefined)) { ret 2; }\n    ret a;\n}\n',
    'm7': 'ngc void fill(edit str s) { s = "toolong"; }\nngc panic i64 main() {\n    str out = "" most 3;\n    fill(out);\n    ret out.len;\n}\n',
    'm8': 'ngc str line(read str word) {\n    str out = "" most 16;\n    for (panic i64 i = 0; i < 3; i++) {\n        out = keep(`${out}${word};`) else { ret out; };\n    }\n    ret out;\n}\nngc panic i64 main() {\n    str a = line("ab");\n    str b = line("abcdefgh");\n    if (a != "ab;ab;ab;") { ret 1; }\n    if (b != "abcdefgh;") { ret 2; }\n    panic i64 r = a.len + b.len * 10;\n    if (r is Undefined) { ret 3; }\n    ret r;\n}\n',
}

def build():
    subprocess.run([sys.executable, os.path.join(ROOT, "frc", "tables.py"), "--check"], check=True)
    os.makedirs(os.path.dirname(FRC), exist_ok=True)
    if os.path.exists(FRC):
        # macOS stops a program whose file was written over.
        os.remove(FRC)
    subprocess.run([MFC] + [os.path.join(ROOT, "frc", f + ".mfahr") for f in FILES] + ["-o", FRC], check=True)


# What frc says, other than warnings: these tests are about errors, and a test program may well leave a variable unread.
def errors_in(out):
    return "".join(line for line in out.splitlines(True) if ": warning: " not in line)


def run(command, name, src):
    r = subprocess.run([FRC], input=f"{command}\n{name}\n".encode() + src.encode(), capture_output=True, timeout=300)
    return r.returncode, r.stdout.decode(errors="replace")


# Separate compilation. `frc sigs` turns an .ifahr into a signature table; the launcher feeds those tables to a check
# as a preamble (tag "import" for a module a program uses, "expect" for the .ifahr a library is checked against). Here
# the tests build that preamble themselves, the way the launcher will.
def sig_table(ifahr_src):
    status, out = run("sigs", "m.ifahr", ifahr_src)
    return (out, "") if status == 0 else (None, out)


def run_modules(main_src, sections):
    """sections: list of (tag, module, libid, ifahr_src). Returns (status, output) of `frc check` on main_src with the
    signature tables fed as a preamble."""
    pre = ""
    for tag, module, libid, ifahr in sections:
        table, err = sig_table(ifahr)
        if table is None:
            return 99, f"sigs of {module} failed: {err}"
        pre += f"\x1e sigs {tag} {module} {libid}\n{table}"
    pre += "\x1e body\n"
    r = subprocess.run([FRC], input=f"check\nmain.fahr\n{pre}{main_src}".encode(), capture_output=True, timeout=300)
    return r.returncode, r.stdout.decode(errors="replace")


def check_stdlib(bad):
    """The standard library in frc/lib: its tests pass under frc test, with the fs capability granted in a folder of
    their own, and its reference pages in docs/lib are the ones frc doc makes from its interfaces."""
    frc = os.path.join(ROOT, "frc", "frc")
    root = tempfile.mkdtemp(prefix="frclib")
    env = dict(os.environ, MFRUN_FS_ROOT=root)
    r = subprocess.run([frc, "test", os.path.join(ROOT, "frc", "lib")], capture_output=True, timeout=1800, env=env)
    out = r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")
    if r.returncode != 0:
        bad.append(f"the standard library's tests: should pass, and give {r.returncode} and {out!r}")
    r = subprocess.run(["sh", os.path.join(ROOT, "frc", "lib", "docs.sh"), "--check"], capture_output=True, timeout=600)
    out = r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")
    if r.returncode != 0:
        bad.append(f"docs/lib: should be what frc doc makes from frc/lib, and {out!r}")


def check_packages(bad):
    """The launcher's package resolver (frc/pkg.sh): a folder dependency and a git dependency resolve to the module roots
    the importer is checked against, fahr.lock pins each, and a bad manifest stops the build."""
    geom_if = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n"
    geom_fa = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s) { ret s.w; }\n"
    main_fa = "import geometry { area, Shape };\nngc panic i64 use(read Shape s) { ret area(s); }\n"
    frc = os.path.join(ROOT, "frc", "frc")

    def write(path, text):
        with open(path, "w") as f:
            f.write(text)

    def check(path):
        r = subprocess.run([frc, "check", path], capture_output=True, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")

    def read(path):
        return open(path).read() if os.path.exists(path) else None

    tmp = tempfile.mkdtemp(prefix="frcpkg")
    try:
        # A folder dependency: geo/ holds the interface, proj/ imports it; the launcher resolves geometry against ../geo.
        geo, proj = os.path.join(tmp, "geo"), os.path.join(tmp, "proj")
        os.makedirs(geo)
        os.makedirs(proj)
        write(os.path.join(geo, "geometry.ifahr"), geom_if)
        write(os.path.join(geo, "geometry.fahr"), geom_fa)
        write(os.path.join(proj, "main.fahr"), main_fa)
        write(os.path.join(proj, "fahr.config"), 'libs { geometry folder "../geo"; }\n')
        lock = os.path.join(proj, "fahr.lock")
        rc, out = check(proj)
        if rc != 0 or errors_in(out):
            bad.append(f"packages: a folder dependency should check clean, and gives {rc} and {out!r}")
        if read(lock) is None or 'geometry folder "../geo"' not in read(lock):
            bad.append(f"packages: fahr.lock should pin the folder dependency, and is {read(lock)!r}")
        # A registry source with no FRC_REGISTRY is refused, naming the library. (The registry resolver itself is
        # exercised in check_registry, with a local fixture.)
        os.remove(lock)
        write(os.path.join(proj, "fahr.config"), 'libs { geometry version "1.0.0"; }\n')
        rc, out = check(proj)
        if rc == 0 or "no registry configured" not in out:
            bad.append(f"packages: a registry source with no FRC_REGISTRY should be refused, and gives {rc} and {out!r}")
        # A folder that is not there is an error, not a silent miss.
        write(os.path.join(proj, "fahr.config"), 'libs { geometry folder "../nope"; }\n')
        rc, out = check(proj)
        if rc == 0 or "is not there" not in out:
            bad.append(f"packages: a missing dependency folder should be an error, and gives {rc} and {out!r}")
        # Resolution is lazy: a declared library the program does not import is left alone, so a registry source and a
        # folder that is not there are both fine as long as nothing imports them. (The program here imports neither.)
        if os.path.exists(lock):
            os.remove(lock)
        write(os.path.join(proj, "main.fahr"), "ngc panic i64 main() { ret 0; }\n")
        write(os.path.join(proj, "fahr.config"), 'libs { geometry version "1.0.0"; mine folder "../nope"; }\n')
        rc, out = check(proj)
        if rc != 0 or errors_in(out):
            bad.append(f"packages: an unimported dependency should not be resolved (lazy), and gives {rc} and {out!r}")
        write(os.path.join(proj, "main.fahr"), main_fa)  # restore for any later use
        # A git dependency, pinned by an exact version to a tag, resolves and is pinned in fahr.lock by commit; the lock is
        # then honoured even when the tag moves (only frc update would move it).
        if shutil.which("git"):
            repo, gproj = os.path.join(tmp, "repo"), os.path.join(tmp, "gproj")
            os.makedirs(repo)
            os.makedirs(gproj)

            def git(*a):
                subprocess.run(["git", "-C", repo, *a], check=True, capture_output=True)

            git("init", "-q")
            git("config", "user.email", "t@t.t")
            git("config", "user.name", "t")
            write(os.path.join(repo, "geometry.ifahr"), geom_if)
            write(os.path.join(repo, "geometry.fahr"), geom_fa)
            git("add", "-A")
            git("commit", "-q", "-m", "one")
            git("tag", "v1.0.0")
            tagged = subprocess.run(["git", "-C", repo, "rev-parse", "v1.0.0"], capture_output=True, text=True).stdout.strip()
            write(os.path.join(gproj, "main.fahr"), main_fa)
            write(os.path.join(gproj, "fahr.config"), f'libs {{ geometry version "1.0.0" git "file://{repo}"; }}\n')
            glock = os.path.join(gproj, "fahr.lock")
            rc, out = check(gproj)
            if rc != 0 or errors_in(out):
                bad.append(f"packages: a git dependency should check clean, and gives {rc} and {out!r}")
            elif read(glock) is None or f'commit "{tagged}"' not in read(glock):
                bad.append(f"packages: fahr.lock should pin the git dependency at {tagged}, and is {read(glock)!r}")
            else:
                write(os.path.join(repo, "geometry.fahr"), geom_fa + "// more\n")
                git("add", "-A")
                git("commit", "-q", "-m", "two")
                git("tag", "-f", "v1.0.0")
                rc, out = check(gproj)
                if rc != 0 or f'commit "{tagged}"' not in read(glock):
                    bad.append(f"packages: fahr.lock should be honoured when the tag moves, and gives {rc} and {read(glock)!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def check_builds(bad):
    """Whole-program builds: frc build compiles every module a program imports with it, and each module's private names
    stay its own. Each project is built and run through the launcher on disk; it needs microFahr's nfas and mfrun."""
    frc = os.path.join(ROOT, "frc", "frc")
    tools = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))
    if not (os.path.exists(os.path.join(tools, "nfas")) and os.path.exists(os.path.join(tools, "mfrun"))):
        print("frc: the build-and-run cases for imports were skipped: microFahr's nfas and mfrun are not in " + tools)
        return

    def write(path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)

    def build_run(label, main, want, part=""):
        exe = os.path.join(tempfile.mkdtemp(prefix="frcrun"), "run")
        r = subprocess.run([frc, "build", main, "-o", exe], capture_output=True, timeout=600)
        out = r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")
        if part:
            if r.returncode == 0 or part not in out:
                bad.append(f"build {label}: should be refused, saying {part!r}, and gives {r.returncode} and {out!r}")
            return
        if r.returncode != 0:
            bad.append(f"build {label}: should build, and gives {r.returncode} and {out!r}")
            return
        r = subprocess.run([exe], capture_output=True, timeout=300)
        if r.returncode != want:
            bad.append(f"build {label}: should end with {want}, and ends with {r.returncode}")

    build_run("examples/modules", os.path.join(ROOT, "examples", "modules", "main.fahr"), 6)
    tmp = tempfile.mkdtemp(prefix="frcbuild")
    try:
        # Two modules, one importing the other; helper is a private name in both and the program's own too, and a field
        # of Cube; Kind's cases cross a module; util is used through an as name.
        nest = os.path.join(tmp, "nest")
        write(os.path.join(nest, "fahr.config"), "underentry print 70;\n")
        write(os.path.join(nest, "geo", "shapes.ifahr"),
              "struct Shape { panic i64 w; panic i64 h; }\nenum Kind { flat, tall }\n"
              "ngc panic i64 area(read Shape s);\nngc Kind kind(read Shape s);\n")
        write(os.path.join(nest, "geo", "shapes.fahr"),
              "struct Shape { panic i64 w; panic i64 h; }\nenum Kind { flat, tall }\n"
              "ngc panic i64 helper(panic i64 x) { ret x + 0; }\n"
              "ngc panic i64 area(read Shape s) { ret helper(s.w * s.h); }\n"
              "ngc Kind kind(read Shape s) {\n    panic i64 h = s.h;\n    panic i64 w = s.w;\n"
              "    if (h is Undefined or w is Undefined) { ret flat; }\n    if (h > w) { ret Kind.tall; }\n    ret flat;\n}\n")
        write(os.path.join(nest, "geo", "solid", "cube.ifahr"),
              "struct Cube { panic i64 w; panic i64 h; panic i64 depth; panic i64 helper; }\nngc panic i64 volume(read Cube c);\n")
        write(os.path.join(nest, "geo", "solid", "cube.fahr"),
              "import geo.shapes { Shape, area };\n"
              "struct Cube { panic i64 w; panic i64 h; panic i64 depth; panic i64 helper; }\n"
              "ngc panic i64 helper(panic i64 x) { ret x * 1; }\n"
              "ngc panic i64 volume(read Cube c) {\n    Shape s = 0;\n    s.w = c.w;\n    s.h = c.h;\n"
              "    ret helper(area(s) * c.depth) + c.helper;\n}\n")
        write(os.path.join(nest, "util.ifahr"), "struct Pair { panic i64 a; panic i64 b; }\nngc panic i64 sum(read Pair p);\n")
        write(os.path.join(nest, "util.fahr"), "struct Pair { panic i64 a; panic i64 b; }\nngc panic i64 sum(read Pair p) { ret p.a + p.b; }\n")
        nest_main = ("import geo.shapes { Shape, kind };\nimport geo.solid.cube { Cube, volume };\nimport util as u;\n"
                     "ngc panic i64 helper() { ret 1; }\n"
                     "ngc panic i64 main() {\n    Shape s = 0;\n    s.w = 2;\n    s.h = 3;\n    Cube c = 0;\n    c.w = s.w;\n"
                     "    c.h = s.h;\n    c.depth = 4;\n    c.helper = 5;\n    u.Pair p = 0;\n    p.a = 1000;\n"
                     "    panic i64 k = match (kind(s)) {\n        flat => 0,\n        tall => 100,\n    };\n"
                     "    ret volume(c) + k + helper() + p.a;\n}\n")
        write(os.path.join(nest, "main.fahr"), nest_main)
        build_run("nested imports", os.path.join(nest, "main.fahr"), 1130 % 256)
        # An interface with lists, a map, an option of a list and a function value in its signatures, and a program that
        # uses each across it: 2 words, 40 from the map, 2 even numbers, and 0 incremented twice.
        coll = os.path.join(tmp, "coll")
        write(os.path.join(coll, "fahr.config"), "underentry print 70;\n")
        coll_sigs = ("gc list<str> words(read str a, read str b);\n"
                     "gc panic i64 lookup(read map<str, panic i64> m, read str k);\n"
                     "gc option<list<panic i64>> evens(read list<panic i64> xs);\n"
                     "ngc panic i64 twiceThen(panic i64 fn(panic i64) f, panic i64 x);\n")
        write(os.path.join(coll, "coll.ifahr"), coll_sigs)
        write(os.path.join(coll, "coll.fahr"),
              "gc list<str> words(read str a, read str b) {\n    list<str> out = [a, b];\n    ret out;\n}\n"
              "gc panic i64 lookup(read map<str, panic i64> m, read str k) {\n"
              "    ret match (m.get(k)) { some v => v.value, none => 0 };\n}\n"
              "gc option<list<panic i64>> evens(read list<panic i64> xs) {\n    list<panic i64> out = [];\n"
              "    for (panic i64 x in xs) {\n        if (x is Undefined) { continue; }\n"
              "        if (x % 2 == 0) { out.push(x); }\n    }\n    if (out.len == 0) { ret none; }\n    ret some(out);\n}\n"
              "ngc panic i64 twiceThen(panic i64 fn(panic i64) f, panic i64 x) { ret f(f(x)); }\n")
        write(os.path.join(coll, "main.fahr"),
              "import coll { words, lookup, evens, twiceThen };\nngc panic i64 inc(panic i64 x) { ret x + 1; }\n"
              "gc panic i64 main() {\n    list<str> w = words(\"a\", \"bc\");\n    map<str, panic i64> m = { \"k\": 40 };\n"
              "    list<panic i64> xs = [1, 2, 3, 4];\n    panic i64 n = 0;\n"
              "    match (evens(xs)) { some e => { n = e.value.len; } none => { n = 50; } }\n"
              "    ret w.len + lookup(m, \"k\") + n + twiceThen(inc, 0);\n}\n")
        build_run("lists, a map and a function value across an interface", os.path.join(coll, "main.fahr"), 46)
        # A list of lists is more than a table carries yet, and is refused at its declaration, not taken for another type.
        write(os.path.join(coll, "deep.ifahr"), "ngc panic i64 n(read list<list<panic i64>> xs);\n")
        write(os.path.join(coll, "deep.fahr"), "ngc panic i64 n(read list<list<panic i64>> xs) { ret xs.len; }\n")
        write(os.path.join(coll, "usedeep.fahr"),
              "import deep { n };\ngc panic i64 main() {\n    list<list<panic i64>> a = [];\n    ret n(a);\n}\n")
        build_run("a list of lists across an interface", os.path.join(coll, "usedeep.fahr"), 0, "frc cannot compile this yet")
        # What is refused: a name the module keeps to itself, a module with no source beside its interface, and a
        # module that does not check.
        write(os.path.join(nest, "private.fahr"), "import geo.shapes { helper };\nngc panic i64 main() { ret 0; }\n")
        build_run("a private name", os.path.join(nest, "private.fahr"), 0, "does not make helper public")
        write(os.path.join(nest, "bare.ifahr"), "ngc panic i64 one();\n")
        write(os.path.join(nest, "nobody.fahr"), "import bare { one };\nngc panic i64 main() { ret 0; }\n")
        build_run("a module with no source", os.path.join(nest, "nobody.fahr"), 0, "has no source beside")
        write(os.path.join(nest, "broken.ifahr"), "ngc panic i64 one();\n")
        write(os.path.join(nest, "broken.fahr"), "ngc panic i64 one() { ret x; }\n")
        write(os.path.join(nest, "usebroken.fahr"), "import broken { one };\nngc panic i64 main() { ret 0; }\n")
        build_run("a module that does not check", os.path.join(nest, "usebroken.fahr"), 0, "the module broken does not check")
        # What a function throws is part of its interface: a throw crosses into the caller's catch, a call outside any try
        # is refused, and a library is held to what its interface says it throws.
        write(os.path.join(nest, "thrower.ifahr"), "enum Oops { bad }\nngc throws(Oops) panic i64 risky(bool b);\n")
        write(os.path.join(nest, "thrower.fahr"), "enum Oops { bad }\nngc throws(Oops) panic i64 risky(bool b) {\n"
              "    if (b) { throw Oops.bad; }\n    ret 1;\n}\n")
        write(os.path.join(nest, "catches.fahr"), "import thrower { risky, Oops };\nngc panic i64 main() {\n"
              "    try { panic i64 x = risky(true); if (x is Undefined) { ret 1; } ret 2; } catch (Oops e) { ret 7; }\n}\n")
        build_run("a throw across an interface", os.path.join(nest, "catches.fahr"), 7)
        write(os.path.join(nest, "uncaught.fahr"), "import thrower { risky, Oops };\nngc panic i64 main() {\n"
              "    panic i64 x = risky(true);\n    if (x is Undefined) { ret 1; }\n    ret x;\n}\n")
        build_run("an uncaught throw across an interface", os.path.join(nest, "uncaught.fahr"), 0, "which nothing catches")
        write(os.path.join(nest, "quiet.ifahr"), "ngc panic i64 risky(bool b);\n")
        write(os.path.join(nest, "quiet.fahr"), "ngc throws(str) panic i64 risky(bool b) {\n    if (b) { throw \"x\"; }\n    ret 1;\n}\n")
        write(os.path.join(nest, "usequiet.fahr"), "import quiet { risky };\nngc panic i64 main() { ret 0; }\n")
        build_run("a library that throws what its interface does not say", os.path.join(nest, "usequiet.fahr"), 0, "what it throws differs")
        # Each case checked on its own, with the tables, and then built: a module's labels brought in with @NAME and used
        # either way; an interface naming a struct of a module it imports; calls through an as name and a full name.
        def check(label, main, part=""):
            r = subprocess.run([frc, "check", main], capture_output=True, timeout=600)
            out = r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")
            if part:
                if r.returncode == 0 or part not in out:
                    bad.append(f"check {label}: should be refused, saying {part!r}, and gives {r.returncode} and {out!r}")
            elif r.returncode != 0:
                bad.append(f"check {label}: should check, and gives {r.returncode} and {out!r}")
        # Generic functions across an interface: their copies are made for the importer's types, written or found from the
        # arguments, through an array, an option, a list and a function value; and a library is held to the interface's
        # type parameters and their places.
        gen = os.path.join(tmp, "gen")
        write(os.path.join(gen, "fahr.config"), "underentry print 70;\n")
        write(os.path.join(gen, "g.ifahr"),
              "ngc T pick<T>(T a, T b, bool c);\ngc option<T> firstOf<T>(read list<T> xs);\n"
              "gc panic i64 countOf<T>(read list<T> xs);\nngc U apply<T, U>(U fn(T) f, T x);\n")
        write(os.path.join(gen, "g.fahr"),
              "ngc T pick<T>(T a, T b, bool c) { ret c ? a : b; }\n"
              "gc option<T> firstOf<T>(read list<T> xs) {\n    for (T x in xs) {\n"
              "        if (x is Undefined) { continue; }\n        ret some(x);\n    }\n    ret none;\n}\n"
              "gc panic i64 countOf<T>(read list<T> xs) { ret xs.len; }\n"
              "ngc U apply<T, U>(U fn(T) f, T x) { ret f(x); }\n")
        write(os.path.join(gen, "main.fahr"),
              "import g { pick, firstOf, countOf, apply };\n"
              "ngc bool odd(panic i64 x) { if (x is Undefined) { ret false; } ret x % 2 == 1; }\n"
              "gc panic i64 main() {\n    list<panic i64> xs = [7, 8, 9];\n    list<str> ws = [\"a\"];\n"
              "    modulo u8[3] p = \"abc\";\n    modulo u8[3] q = \"xyz\";\n    modulo u8[3] r = pick(p, q, false);\n"
              "    panic i64 n = pick<panic i64>(1, 2, true);\n"
              "    match (firstOf(xs)) { some e => { n = n + e.value; } none => { n = 50; } }\n"
              "    if (apply(odd, n)) { n = n + 100; }\n"
              "    ret n + countOf(xs) + countOf(ws) + r[0] as panic i64 - 120;\n}\n")
        build_run("generic functions across an interface", os.path.join(gen, "main.fahr"), 12)
        write(os.path.join(gen, "mixed.fahr"),
              "import g { pick };\nngc panic i64 main() {\n    panic i64 a = 3;\n    ret pick(a, true, false);\n}\n")
        build_run("a generic's type given two types", os.path.join(gen, "mixed.fahr"), 0, "two types")
        write(os.path.join(gen, "h.ifahr"), "ngc T pick<T>(T a, T b, bool c);\nngc T keep<T>(T a);\n")
        write(os.path.join(gen, "h.fahr"),
              "ngc T pick<T>(T a, T b, panic i64 c) { ret a; }\nngc U keep<T, U>(U a) { ret a; }\n")
        write(os.path.join(gen, "useh.fahr"), "import h { pick };\nngc panic i64 main() { ret 0; }\n")
        build_run("a generic that is not its interface's", os.path.join(gen, "useh.fahr"), 0, "a parameter differs")
        build_run("a generic with more types than its interface's", os.path.join(gen, "useh.fahr"), 0,
                  "the number of type parameters differs")
        # An option or a result among a function's parameters, read from a table, generic or not: the parts of its cases
        # are not taken for the function's own.
        write(os.path.join(gen, "o.ifahr"),
              "ngc T orElse<T>(option<T> o, T d);\nngc panic i64 sizeOf(result<panic i64, bool> r, panic i64 d);\n")
        write(os.path.join(gen, "o.fahr"),
              "ngc T orElse<T>(option<T> o, T d) { match (o) { some v => { ret v.value; } none => { ret d; } } }\n"
              "ngc panic i64 sizeOf(result<panic i64, bool> r, panic i64 d) { match (r) { ok v => { ret v.value; } err => { ret d; } } }\n")
        write(os.path.join(gen, "useo.fahr"),
              "import o { orElse, sizeOf };\ngc panic i64 main() {\n    option<modulo u8> a = some(4);\n    option<modulo u8> b = none;\n"
              "    result<panic i64, bool> r = err(true);\n"
              "    ret (orElse(a, 1) + orElse(b, 2)) as panic i64 + sizeOf(r, 30);\n}\n")
        build_run("an option and a result among a table's parameters", os.path.join(gen, "useo.fahr"), 36)
        # Two str compared where a condition is: by what they hold, not where they are.
        write(os.path.join(gen, "strif.fahr"),
              "ngc panic i64 main() {\n    str a = \"f\" + \"f\";\n    str b = \"ff\";\n    panic i64 n = 0;\n"
              "    if (a == b) { n = n + 1; }\n    if (b == \"ff\") { n = n + 2; }\n    if (a != \"ff\") { n = n + 100; }\n"
              "    if (a < \"fg\" and \"g\" > a) { n = n + 4; }\n    while (a != \"ff\") { ret 99; }\n    ret n;\n}\n")
        build_run("str compared in a condition", os.path.join(gen, "strif.fahr"), 7)
        # x is Undefined in a copy of a generic, for a type that has no Undefined, is false; written out where nothing is
        # generic, it is refused as a test that can do nothing.
        write(os.path.join(gen, "never.fahr"),
              "ngc T least<T>(T a, T b) {\n    if (a is Undefined) { ret a; }\n    if (b is Undefined) { ret b; }\n"
              "    if (b < a) { ret b; }\n    ret a;\n}\n"
              "ngc panic i64 main() {\n    panic i64 x = least<panic i64>(3, 5);\n    modulo u8 y = least<modulo u8>(200, 100);\n"
              "    str s = least<str>(\"b\", \"a\");\n    f64 f = least<f64>(1.5, 2.5);\n    i64 in 0..10 r = least<i64 in 0..10>(4, 7);\n"
              "    if (f > 2.0) { ret 1; }\n    ret x + y as panic i64 + s.len + r;\n}\n")
        build_run("is Undefined in a copy of a generic, for a type with no Undefined", os.path.join(gen, "never.fahr"), 108)
        write(os.path.join(gen, "neverplain.fahr"),
              "ngc panic i64 main() {\n    modulo u8 a = 3;\n    if (a is Undefined) { ret 1; }\n    ret 0;\n}\n")
        build_run("is Undefined where nothing is generic, for a type with no Undefined", os.path.join(gen, "neverplain.fahr"), 0,
                  "is never Undefined")
        # A str through a function value, given and given back, and one that would grow without end going round through one.
        write(os.path.join(gen, "fnstr.fahr"),
              "ngc str name(panic i64 x) {\n    if (x is Undefined) { ret \"none\"; }\n    if (x > 2) { ret \"many\"; }\n    ret \"few\";\n}\n"
              "ngc str twice(str s) { ret s + s; }\n"
              "ngc str apply(str fn(panic i64) f, panic i64 n) { ret f(n); }\n"
              "ngc panic i64 main() {\n    str fn(panic i64) g = name;\n    str a = apply(g, 5);\n    str b = g(1);\n"
              "    str fn(str) t = twice;\n    str c = t(a + b);\n    if (c != \"manyfewmanyfew\") { ret 1; }\n"
              "    ret a.len + b.len * 10 + c.len * 100;\n}\n")
        build_run("a str given to and given back by a function value", os.path.join(gen, "fnstr.fahr"), (4 + 30 + 1400) % 256)
        write(os.path.join(gen, "fnstrgrow.fahr"),
              "ngc str twice(str s) { ret s + s; }\n"
              "ngc panic i64 main() {\n    str fn(str) t = twice;\n    str c = \"a\";\n"
              "    for (panic i64 i = 0; i < 3; i++) { c = t(c); }\n    ret c.len;\n}\n")
        build_run("a str that grows going round through a function value", os.path.join(gen, "fnstrgrow.fahr"), 0,
                  "could grow without end")
        # A str with its own bound: appended to in a loop, with an else or skip where a value could be longer; the variable keeps what
        # it had when one does not fit; and each way a write is refused.
        most = os.path.join(tmp, "most")
        for name, want, part in [("m1", 83, ""), ("m2", 0, "so it needs an else"), ("m3", 0, "so this else does nothing"),
                                 ("m4", 3, ""), ("m5", 0, "only a str has a most"), ("m6", 2, ""),
                                 ("m7", 0, "can write more than the most"), ("m8", 99, "")]:
            write(os.path.join(most, name + ".fahr"), MOST[name])
            build_run(f"a str with a most, {name}", os.path.join(most, name + ".fahr"), want, part)
        gaps = os.path.join(tmp, "gaps")
        write(os.path.join(gaps, "fahr.config"), "underentry print 70;\n")
        write(os.path.join(gaps, "geo", "shapes.ifahr"),
              "@SIDES (64)\n@BASE (10)\nstruct Shape { panic i64 w; panic i64 h; }\nenum Kind { flat, tall }\n"
              "ngc panic i64 area(read Shape s);\nngc Kind kind(read Shape s);\n")
        write(os.path.join(gaps, "geo", "shapes.fahr"),
              "@SIDES (64)\n@BASE (10)\nstruct Shape { panic i64 w; panic i64 h; }\nenum Kind { flat, tall }\n"
              "ngc panic i64 area(read Shape s) { ret s.w * s.h + 0 * BASE; }\n"
              "ngc Kind kind(read Shape s) {\n    panic i64 h = s.h;\n    panic i64 w = s.w;\n"
              "    if (h is Undefined or w is Undefined) { ret flat; }\n    if (h > w) { ret Kind.tall; }\n    ret flat;\n}\n")
        write(os.path.join(gaps, "geo", "solid", "cube.ifahr"),
              "import geo.shapes { Shape };\nstruct Cube { Shape base; panic i64 depth; }\n"
              "ngc panic i64 volume(read Cube c);\nngc Shape face(read Cube c);\n")
        write(os.path.join(gaps, "geo", "solid", "cube.fahr"),
              "import geo.shapes { Shape, area };\nstruct Cube { Shape base; panic i64 depth; }\n"
              "ngc panic i64 volume(read Cube c) { ret area(c.base) * c.depth; }\nngc Shape face(read Cube c) { ret c.base; }\n")
        cases = [
            ("imported labels", "import geo.shapes { @SIDES, Shape };\nngc panic i64 BASE() { ret 3; }\n"
             "ngc panic i64 main() { ret geo.shapes.SIDES + BASE() + SIDES; }\n", 131),
            ("an interface naming another module's struct",
             "import geo.shapes { Shape };\nimport geo.solid.cube { Cube, volume, face };\n"
             "ngc panic i64 main() {\n    Shape s = 0;\n    s.w = 2;\n    s.h = 3;\n    Cube c = 0;\n    c.base = s;\n"
             "    c.depth = 4;\n    Shape f = face(c);\n    ret volume(c) + f.w;\n}\n", 26),
            ("calls through as and full names",
             "import geo.shapes as sh;\nimport geo.solid.cube;\n"
             "ngc panic i64 main() {\n    sh.Shape s = 0;\n    s.w = 2;\n    s.h = 3;\n    geo.solid.cube.Cube c = 0;\n"
             "    c.base = s;\n    c.depth = 1;\n    panic i64 k = match (sh.kind(s)) {\n        flat => 0,\n        tall => 100,\n    };\n"
             "    ret sh.area(s) + k + geo.solid.cube.volume(c);\n}\n", 112),
        ]
        for label, text, want in cases:
            path = os.path.join(gaps, label.split()[0] + str(len(text)) + ".fahr")
            write(path, text)
            check(label, path)
            build_run(label, path, want)
        write(os.path.join(gaps, "nolabel.fahr"), "import geo.shapes { @NOPE };\nngc panic i64 main() { ret 0; }\n")
        check("a label the module does not have", os.path.join(gaps, "nolabel.fahr"), "does not make the label NOPE public")
        write(os.path.join(gaps, "unbrought.fahr"), "import geo.shapes { Shape };\nngc panic i64 main() { ret SIDES; }\n")
        check("a label not brought in", os.path.join(gaps, "unbrought.fahr"), "not declared: SIDES")
        # A library from a git dependency, pinned in fahr.lock, built with the program.
        if shutil.which("git"):
            repo, gproj = os.path.join(tmp, "repo"), os.path.join(tmp, "gproj")
            write(os.path.join(repo, "geometry.ifahr"), "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n")
            write(os.path.join(repo, "geometry.fahr"), "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s) { ret s.w; }\n")
            for a in (["init", "-q"], ["config", "user.email", "t@t.t"], ["config", "user.name", "t"], ["add", "-A"],
                      ["commit", "-q", "-m", "one"], ["tag", "v1.0.0"]):
                subprocess.run(["git", "-C", repo, *a], check=True, capture_output=True)
            write(os.path.join(gproj, "fahr.config"), f'libs {{ geometry version "1.0.0" git "file://{repo}"; }}\n')
            write(os.path.join(gproj, "main.fahr"),
                  "import geometry { area, Shape };\nngc panic i64 main() {\n    Shape s = 0;\n    s.w = 9;\n"
                  "    panic i64 a = area(s);\n    if (a is Undefined) { ret 1; }\n    ret a;\n}\n")
            build_run("a git dependency", os.path.join(gproj, "main.fahr"), 9)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def check_progress(bad):
    """frc build's progress display (frc/progress.sh) is drawn only on a terminal: never into a pipe or a file, and not
    with --no-progress, FRC_PROGRESS=never, TERM=dumb or CI. On a terminal it goes before frc ends, and an error is
    written after it is gone. The builds run on a pseudo-terminal; they need microFahr's nfas and mfrun."""
    import pty  # noqa: F401  (a pseudo-terminal is needed; where there is none, the cases are skipped)
    import select
    frc = os.path.join(ROOT, "frc", "frc")
    tools = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))
    if not (os.path.exists(os.path.join(tools, "nfas")) and os.path.exists(os.path.join(tools, "mfrun"))):
        print("frc: the progress display cases were skipped: microFahr's nfas and mfrun are not in " + tools)
        return
    base = {k: v for k, v in os.environ.items() if k not in ("CI", "NO_COLOR", "FRC_PROGRESS", "FRC_PROGRESS_FD", "FRC_COLOR")}
    base.update(TERM="xterm-256color", LANG="en_US.UTF-8", COLUMNS="90", LINES="30")
    main = os.path.join(ROOT, "examples", "modules", "main.fahr")
    tmp = tempfile.mkdtemp(prefix="frcprogress")

    def on_tty(args, env):
        m, s = os.openpty()
        p = subprocess.Popen([frc, "build"] + args, stdin=s, stdout=s, stderr=s, env=env, start_new_session=True)
        os.close(s)
        out = b""
        while True:
            r, _, _ = select.select([m], [], [], 0.1)
            if r:
                try:
                    d = os.read(m, 65536)
                except OSError:
                    d = b""
                if not d:
                    break
                out += d
            elif p.poll() is not None:
                break
        os.close(m)
        return p.wait(timeout=600), out.decode(errors="replace")

    try:
        exe = os.path.join(tmp, "run")
        r = subprocess.run([frc, "build", main, "-o", exe], capture_output=True, env=base, timeout=600)
        piped = r.stdout + r.stderr
        if r.returncode != 0 or b"\x1b" in piped or b"Project compilation" in piped:
            bad.append(f"progress: a build into pipes should write nothing, and gives {r.returncode} and {piped!r}")
        for label, args, env in [("--no-progress", ["--no-progress"], base), ("FRC_PROGRESS=never", [], dict(base, FRC_PROGRESS="never")),
                                 ("TERM=dumb", [], dict(base, TERM="dumb")), ("CI", [], dict(base, CI="true"))]:
            rc, out = on_tty(args + [main, "-o", exe], env)
            if rc != 0 or "Project compilation" in out or "\x1b[?25l" in out:
                bad.append(f"progress: {label} on a terminal should draw nothing, and gives {rc} and {out!r}")
        rc, out = on_tty([main, "-o", exe], base)
        if rc != 0 or "Project compilation" not in out or not out.endswith("\x1b[J\x1b[?25h") \
                or out.count("\x1b[J") != 1:
            bad.append(f"progress: a build on a terminal should draw the display and take it away, and gives {rc} and {out[-300:]!r}")
        r = subprocess.run([exe], capture_output=True, timeout=300)
        if r.returncode != 6:
            bad.append(f"progress: the program built on a terminal should end with 6, and ends with {r.returncode}")
        # A module with an error: the error comes after the display is gone, and the display is not drawn again.
        proj = os.path.join(tmp, "mods")
        shutil.copytree(os.path.join(ROOT, "examples", "modules"), proj)
        g = os.path.join(proj, "geometry.fahr")
        with open(g) as f:
            text = f.read()
        with open(g, "w") as f:
            f.write(text.replace("ret s.w;", "ret s.zz;"))
        rc, out = on_tty([os.path.join(proj, "main.fahr"), "-o", exe], base)
        after = out.rsplit("\x1b[J\x1b[?25h", 1)[-1] if "\x1b[J\x1b[?25h" in out else ""
        if rc != 1 or "Project compilation" not in out or "has an error" not in after or "Project compilation" in after:
            bad.append(f"progress: an error should be written after the display is gone, and gives {rc} and {out[-400:]!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def check_keygen(bad):
    """frc keygen N [-o FILE] [--hex]: N bytes from the system, a file only its owner reads, hex digits with --hex, and never raw bytes to a terminal."""
    launcher = os.path.join(ROOT, "frc", "frc")

    def keygen(*args):
        return subprocess.run([launcher, "keygen", *args], capture_output=True, timeout=60)
    r = keygen("32")
    if r.returncode != 0 or len(r.stdout) != 32:
        bad.append(f"frc keygen 32 gives {r.returncode} and {len(r.stdout)} bytes, not 32")
    if keygen("32").stdout == r.stdout:
        bad.append("frc keygen 32 gave the same key twice")
    r = keygen("32", "--hex")
    if r.returncode != 0 or not re.fullmatch(rb"[0-9a-f]{64}\n", r.stdout):
        bad.append(f"frc keygen 32 --hex gives {r.returncode} and {r.stdout!r}, not 64 hex digits")
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "k.key")
        r = keygen("48", "-o", path)
        if r.returncode != 0 or r.stdout or os.path.getsize(path) != 48 or os.stat(path).st_mode & 0o077:
            bad.append(f"frc keygen 48 -o k.key gives {r.returncode}, {r.stdout!r}, and a file of {os.path.getsize(path)} bytes, mode {os.stat(path).st_mode:o}")
        if os.listdir(d) != ["k.key"]:
            bad.append(f"frc keygen -o leaves {os.listdir(d)}")
    for args, part in [(("31",), "a key is from 32"), ((), "usage: frc keygen"), (("x",), "usage: frc keygen"), (("32", "32"), "usage: frc keygen"),
                       (("32", "-o"), "usage: frc keygen"), (("123456789",), "a key is from 32")]:
        r = keygen(*args)
        if r.returncode != 2 or r.stdout or part not in r.stderr.decode():
            bad.append(f"frc keygen {' '.join(args)} gives {r.returncode}, {r.stdout!r} and {r.stderr!r}, not {part!r}")
    # A terminal gets hex digits, never the raw bytes.
    import pty
    for args, raw in [(("32",), True), (("32", "--hex"), False)]:
        pid, fd = pty.fork()
        if pid == 0:
            os.execv(launcher, [launcher, "keygen", *args])
        said = b""
        while True:
            try:
                got = os.read(fd, 1024)
            except OSError:
                break
            if not got:
                break
            said += got
        status = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
        if raw and (status != 2 or b"do not go to a terminal" not in said) or not raw and (status != 0 or not re.search(rb"[0-9a-f]{64}", said)):
            bad.append(f"frc keygen {' '.join(args)} on a terminal gives {status} and {said!r}")


def check_registry(bad):
    """The launcher's registry source (frc/pkg.sh with FRC_REGISTRY): a library is fetched from a local registry by
    version, its bundle checked against the sha256 src-digest (always) and the index signature (best-effort,
    ssh-keygen -Y), unpacked, and pinned in fahr.lock. A tampered blob or a bad signature stops the build."""
    geom_if = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n"
    geom_fa = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s) { ret s.w; }\n"
    main_fa = "import geometry { area, Shape };\nngc panic i64 use(read Shape s) { ret area(s); }\n"
    frc = os.path.join(ROOT, "frc", "frc")

    def write(path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)

    def read(path):
        return open(path).read() if os.path.exists(path) else None

    def check(path, reg):
        env = dict(os.environ, FRC_REGISTRY=reg, FRC_COLOR="never")
        r = subprocess.run([frc, "check", path], capture_output=True, env=env, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")

    # The best-effort signature warning is not an error; drop it before checking a run came out clean.
    def clean(out):
        return "".join(ln for ln in errors_in(out).splitlines(True) if "signature not checked" not in ln)

    tmp = tempfile.mkdtemp(prefix="frcreg")
    try:
        pkg = os.path.join(tmp, "pkgsrc")
        write(os.path.join(pkg, "geometry.ifahr"), geom_if)
        write(os.path.join(pkg, "geometry.fahr"), geom_fa)
        reg = os.path.join(tmp, "registry")

        # Publish a version: tar the package's files, store the blob content-addressed by its sha256, return the index row.
        def publish(version):
            blob = os.path.join(tmp, f"bundle-{version}.tar")
            with tarfile.open(blob, "w") as t:
                for f in ("geometry.ifahr", "geometry.fahr"):
                    t.add(os.path.join(pkg, f), arcname=f)
            data = open(blob, "rb").read()
            digest = hashlib.sha256(data).hexdigest()
            rel = f"blobs/{digest[:2]}/{digest}.tar"
            write_bytes = os.path.join(reg, rel)
            os.makedirs(os.path.dirname(write_bytes), exist_ok=True)
            with open(write_bytes, "wb") as f:
                f.write(data)
            return version, f"sha256:{digest}", rel

        rows = [publish("1.0.0"), publish("1.1.0")]
        idx = os.path.join(reg, "index", "ge", "geometry")
        write(idx, "".join(f"{v} {d} {rel}\n" for v, d, rel in rows))
        write(os.path.join(reg, "root.txt"), "format 1\nprincipal registry@fahr\n")
        digest_of = {v: d for v, d, _ in rows}

        have_ssh = shutil.which("ssh-keygen") is not None
        if have_ssh:
            key = os.path.join(tmp, "regkey")
            subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", "registry@fahr", "-f", key],
                           stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
            pub = open(key + ".pub").read().split()
            write(os.path.join(reg, "allowed_signers"), f"registry@fahr {pub[0]} {pub[1]}\n")
            subprocess.run(["ssh-keygen", "-Y", "sign", "-f", key, "-n", "fahr-registry", idx],
                           stdin=subprocess.DEVNULL, capture_output=True, timeout=60)

        def project(config):
            p = os.path.join(tmp, "proj")
            if os.path.exists(p):
                shutil.rmtree(p)
            os.makedirs(p)
            write(os.path.join(p, "main.fahr"), main_fa)
            write(os.path.join(p, "fahr.config"), config)
            return p

        # An exact version resolves, is pinned by src-digest, and re-checks clean honouring the lock.
        p = project('libs { geometry version "1.0.0"; }\n')
        rc, out = check(p, reg)
        if rc != 0 or clean(out):
            bad.append(f"registry: an exact version should resolve clean, and gives {rc} and {out!r}")
        elif f'src-digest "{digest_of["1.0.0"]}"' not in (read(os.path.join(p, "fahr.lock")) or ""):
            bad.append(f"registry: fahr.lock should pin the src-digest, and is {read(os.path.join(p, 'fahr.lock'))!r}")
        else:
            rc, out = check(p, reg)
            if rc != 0 or clean(out):
                bad.append(f"registry: honouring the lock should re-check clean, and gives {rc} and {out!r}")

        # A ^range and latest both pick the newest version, 1.1.0.
        for sel in ('version "^1.0"', "latest build"):
            p = project(f"libs {{ geometry {sel}; }}\n")
            rc, out = check(p, reg)
            if rc != 0 or clean(out) or f'src-digest "{digest_of["1.1.0"]}"' not in (read(os.path.join(p, "fahr.lock")) or ""):
                bad.append(f"registry: {sel} should pick 1.1.0, and gives {rc}, {out!r} and lock {read(os.path.join(p, 'fahr.lock'))!r}")

        # An imported registry library with no FRC_REGISTRY is an error naming it.
        p = project('libs { geometry version "1.0.0"; }\n')
        r = subprocess.run([frc, "check", p], capture_output=True, env=dict(os.environ, FRC_COLOR="never"), timeout=300)
        o = (r.stdout + r.stderr).decode(errors="replace")
        if r.returncode == 0 or "no registry configured" not in o:
            bad.append(f"registry: an imported registry library with no FRC_REGISTRY should be refused, and gives {r.returncode} and {o!r}")

        # A tampered blob fails the sha256 check.
        reg2 = os.path.join(tmp, "registry2")
        shutil.copytree(reg, reg2)
        with open(glob.glob(os.path.join(reg2, "blobs", "*", "*.tar"))[0], "ab") as f:
            f.write(b"corrupt")
        p = project('libs { geometry version "1.0.0"; }\n')
        rc, out = check(p, reg2)
        if rc == 0 or "may be tampered" not in out:
            bad.append(f"registry: a tampered blob should fail the digest check, and gives {rc} and {out!r}")

        # A present but bad signature is a hard error; no signature at all only warns (ssh-keygen needed to check either).
        if have_ssh:
            reg3 = os.path.join(tmp, "registry3")
            shutil.copytree(reg, reg3)
            # Tamper the signed index after the fact: add a line the signature does not cover, so the check fails. (The
            # 1.0.0 row is untouched, so the digest check still passes and it is the signature that stops the build.)
            with open(os.path.join(reg3, "index", "ge", "geometry"), "a") as f:
                f.write("9.9.9 sha256:dead blobs/de/dead.tar\n")
            p = project('libs { geometry version "1.0.0"; }\n')
            rc, out = check(p, reg3)
            if rc == 0 or "signature" not in out:
                bad.append(f"registry: a bad index signature should stop the build, and gives {rc} and {out!r}")
            reg4 = os.path.join(tmp, "registry4")
            shutil.copytree(reg, reg4)
            os.remove(os.path.join(reg4, "index", "ge", "geometry.sig"))
            p = project('libs { geometry version "1.0.0"; }\n')
            rc, out = check(p, reg4)
            if rc != 0 or clean(out) or "signature not checked" not in out:
                bad.append(f"registry: with no signature the build should warn and trust the digest, and gives {rc} and {out!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def check_sigdiff(bad):
    """The launcher's `frc sigdiff OLD.ifahr NEW.ifahr`: it says whether NEW's public interface is the same as OLD's, a
    compatible addition (names added, none removed or changed), or a breaking change (a public name gone or its signature
    changed). The two interfaces become signature tables through `frc sigs`, matched by name."""
    frc = os.path.join(ROOT, "frc", "frc")
    old = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n"
    same = old
    compat = old + "ngc panic i64 perimeter(read Shape s);\n"       # a name added
    changed = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s, panic i64 k);\n"  # area's signature changed
    removed = "struct Shape { panic i64 w; panic i64 h; }\n"        # area gone
    junk = "ngc panic i64 area(read Shape\n"                        # will not read as an interface

    def sigdiff(a, b):
        r = subprocess.run([frc, "sigdiff", a, b], capture_output=True, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace"), r.stderr.decode(errors="replace")

    tmp = tempfile.mkdtemp(prefix="frcsig")
    try:
        paths = {}
        for nm, src in (("old", old), ("same", same), ("compat", compat), ("changed", changed), ("removed", removed), ("junk", junk)):
            p = os.path.join(tmp, nm + ".ifahr")
            with open(p, "w") as f:
                f.write(src)
            paths[nm] = p
        for a, b, want in (("old", "same", "same"), ("old", "compat", "compatible"), ("old", "changed", "breaking"),
                           ("old", "removed", "breaking"), ("compat", "old", "breaking")):
            rc, out, err = sigdiff(paths[a], paths[b])
            if rc != 0 or out.strip() != want:
                bad.append(f"sigdiff: {a} vs {b} should be {want!r}, and gives {rc}, {out!r} and {err!r}")
        # Two files, no more and no less: a usage error on stderr.
        r = subprocess.run([frc, "sigdiff", paths["old"]], capture_output=True, timeout=300)
        if r.returncode != 2 or b"usage:" not in r.stderr:
            bad.append(f"sigdiff: one file should be a usage error, and gives {r.returncode} and {r.stderr.decode(errors='replace')!r}")
        # A file that is not there is named, not a silent miss.
        rc, out, err = sigdiff(paths["old"], os.path.join(tmp, "nope.ifahr"))
        if rc != 2 or "no such file" not in err:
            bad.append(f"sigdiff: a missing file should be an error, and gives {rc}, {out!r} and {err!r}")
        # An interface that will not read is reported, and the diff exits 1 rather than guessing.
        rc, out, err = sigdiff(paths["old"], paths["junk"])
        if rc != 1 or not err.strip():
            bad.append(f"sigdiff: an unreadable interface should be reported and exit 1, and gives {rc}, {out!r} and {err!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def check_trust_verify(bad):
    """The launcher's `frc trust [PKG]` and `frc verify [PKG]`, both read-only, both --json. trust reports each
    dependency's source, trust tier and capability demand — read by compiling the dependency, so a capability a library
    uses privately (not in its interface) still shows. verify re-fetches and re-checks each dependency against what
    fahr.lock pins, and fails on a tampered blob. A local registry fixture: codec's implementation calls a PRIVATE host
    on capability 1 that its interface hides."""
    codec_if = "ngc panic i64 encode(read panic i64 x);\n"
    codec_fa = "host void trace(read panic u8[] s) = 1;\nngc panic i64 encode(read panic i64 x) { trace(\"e\\n\"); ret x; }\n"
    main_fa = "import codec { encode };\nngc panic i64 use(read panic i64 x) { ret encode(x); }\n"
    frc = os.path.join(ROOT, "frc", "frc")

    def write(path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)

    def run(args, reg, cwd):
        env = dict(os.environ, FRC_COLOR="never")
        if reg is not None:
            env["FRC_REGISTRY"] = reg
        r = subprocess.run([frc, *args], capture_output=True, env=env, cwd=cwd, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace"), r.stderr.decode(errors="replace")

    tmp = tempfile.mkdtemp(prefix="frctrust")
    try:
        pkg = os.path.join(tmp, "pkgsrc")
        write(os.path.join(pkg, "codec.ifahr"), codec_if)
        write(os.path.join(pkg, "codec.fahr"), codec_fa)
        reg = os.path.join(tmp, "registry")
        blob = os.path.join(tmp, "codec.tar")
        with tarfile.open(blob, "w") as t:
            for f in ("codec.ifahr", "codec.fahr"):
                t.add(os.path.join(pkg, f), arcname=f)
        digest = hashlib.sha256(open(blob, "rb").read()).hexdigest()
        rel = f"blobs/{digest[:2]}/{digest}.tar"
        os.makedirs(os.path.dirname(os.path.join(reg, rel)), exist_ok=True)
        shutil.copyfile(blob, os.path.join(reg, rel))
        write(os.path.join(reg, "index", "co", "codec"), f"1.0.0 sha256:{digest} {rel}\n")
        write(os.path.join(reg, "root.txt"), "format 1\nprincipal registry@fahr\n")

        proj = os.path.join(tmp, "proj")
        write(os.path.join(proj, "main.fahr"), main_fa)
        write(os.path.join(proj, "fahr.config"), 'libs { codec version "1.0.0"; }\n')

        # trust before any lock: it reports, and leaves no fahr.lock behind (read-only).
        rc, out, err = run(["trust"], reg, proj)
        if rc != 0:
            bad.append(f"trust: should report and exit 0, and gives {rc}, {out!r} and {err!r}")
        if os.path.exists(os.path.join(proj, "fahr.lock")):
            bad.append("trust: must not write fahr.lock when none existed (it is read-only)")
        # The capability the interface hides (a private host on 1) is reported, because trust compiles the dependency.
        if "checked" not in out or "1 (print)" not in out:
            bad.append(f"trust: should show codec as checked reaching 1 (print), and gives {out!r}")

        rc, out, err = run(["trust", "--json"], reg, proj)
        try:
            obj = json.loads(out.strip().splitlines()[0])
        except (ValueError, IndexError):
            obj = None
        if not obj or obj.get("library") != "codec" or obj.get("tier") != "checked" \
                or obj.get("capability_source") != "compiled" \
                or not any(c.get("n") == 1 and c.get("name") == "print" for c in obj.get("capabilities", [])):
            bad.append(f"trust --json: codec should be checked/compiled reaching capability 1 print, and gives {out!r}")

        # trust names an unknown package as a usage error (it needs no lock).
        rc, out, err = run(["trust", "nope"], reg, proj)
        if rc != 2 or "no dependency nope" not in err:
            bad.append(f"trust nope: should be a usage error naming it, and gives {rc}, {out!r} and {err!r}")

        # verify before a lock: nothing is pinned, so it refuses.
        rc, out, err = run(["verify"], reg, proj)
        if rc != 2 or "no fahr.lock" not in err:
            bad.append(f"verify with no lock: should refuse, and gives {rc}, {out!r} and {err!r}")

        # Build the lock, then verify passes (exit 0, ok).
        run(["check", "."], reg, proj)
        if not os.path.exists(os.path.join(proj, "fahr.lock")):
            bad.append("verify: expected check to write fahr.lock")
        rc, out, err = run(["verify"], reg, proj)
        if rc != 0 or " ok" not in out:
            bad.append(f"verify on a clean lock: should pass, and gives {rc}, {out!r} and {err!r}")
        rc, out, err = run(["verify", "--json"], reg, proj)
        if '"result":"ok"' not in out:
            bad.append(f"verify --json on a clean lock: should be ok, and gives {out!r}")
        # With a lock present, verify names an unknown package as a usage error too.
        rc, out, err = run(["verify", "nope"], reg, proj)
        if rc != 2 or "no dependency nope" not in err:
            bad.append(f"verify nope: should be a usage error naming it, and gives {rc}, {out!r} and {err!r}")

        # Tamper the blob (and clear the unpacked cache so the digest is recomputed): verify fails, exit 1.
        shutil.rmtree(os.path.join(proj, "build"), ignore_errors=True)
        with open(os.path.join(reg, rel), "ab") as f:
            f.write(b"corrupt")
        rc, out, err = run(["verify"], reg, proj)
        if rc != 1 or "may be tampered" not in out:
            bad.append(f"verify on a tampered blob: should fail and exit 1, and gives {rc}, {out!r} and {err!r}")
        shutil.rmtree(os.path.join(proj, "build"), ignore_errors=True)
        rc, out, err = run(["verify", "--json"], reg, proj)
        if '"result":"failed"' not in out:
            bad.append(f"verify --json on a tampered blob: should be failed, and gives {out!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


# A library interface used across the module tests: a struct and a function over it, and a second one-function library.
GEOM = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n"
LIB = "ngc panic i64 twice(panic i64 x);\n"
# An interface that makes an enum public, one that returns option and result, and one with a result of an enum.
ENUMLIB = "enum Color { red, green, blue }\nngc Color pick();\n"
RESLIB = "ngc result<panic i64 in 0..100, panic i64 in 0..100> checked(panic i64 in 0..100 a);\nngc option<panic i64 in 0..100> maybe(panic i64 in 0..100 a);\n"
FSLIB = "enum FileError { notFound, denied, busy }\nngc result<panic i64 in 0..100, FileError> openf(panic i64 in 0..100 a);\n"
# An error enum reused by the file-ABI cases below, which carry str, byte buffers, unsigned counts and ranged handles over the boundary.
FE = "enum FileError { notFound, denied, busy }\n"

# (name, main source, sections, part of the message, or "" when it should check clean)
MODULES = [
    ("brace import of a struct and a function",
     "import geometry { area, Shape };\nngc panic i64 use(read Shape s) { ret area(s); }\n",
     [("import", "geometry", "geo", GEOM)], ""),
    ("a public name used qualified",
     "import geometry;\nngc panic i64 w(read geometry.Shape s) { ret 0; }\n",
     [("import", "geometry", "geo", GEOM)], ""),
    ("calling an imported function",
     "import lib { twice };\nngc panic i64 u(panic i64 x) { ret twice(x); }\n",
     [("import", "lib", "lib1", LIB)], ""),
    ("the same library imported twice under the same name",
     "import geometry;\nimport geometry;\nngc void f() { }\n",
     [("import", "geometry", "geo", GEOM)], "already imported"),
    ("the same library imported twice under two names",
     "import geometry;\nimport geo2;\nngc void f() { }\n",
     [("import", "geometry", "geo", GEOM), ("import", "geo2", "geo", GEOM)], "already imported"),
    ("a module that was not found",
     "import nope;\nngc void f() { }\n",
     [], "cannot find a module named nope"),
    ("a name the module does not make public",
     "import geometry { helper };\nngc void f() { }\n",
     [("import", "geometry", "geo", GEOM)], "does not make helper public"),
    ("a library that matches its interface",
     "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s) { ret s.w; }\n",
     [("expect", "geometry", "geo", GEOM)], ""),
    ("a library missing a declared function",
     "struct Shape { panic i64 w; panic i64 h; }\n",
     [("expect", "geometry", "geo", GEOM)], "does not define the function area"),
    ("a library whose function does not match its interface",
     "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(edit Shape s) { ret s.w; }\n",
     [("expect", "geometry", "geo", GEOM)], "a parameter differs"),
    ("an enum brought in from a module",
     "import pal { Color, pick };\nngc panic i64 use() {\n    Color c = pick();\n    ret match (c) { red => 0, green => 1, blue => 2 };\n}\n",
     [("import", "pal", "pal", ENUMLIB)], ""),
    ("option and result imported, re-made for the same types",
     "import math { checked, maybe };\nngc panic i64 r() {\n    result<panic i64 in 0..100, panic i64 in 0..100> a = checked(10);\n    option<panic i64 in 0..100> b = maybe(5);\n    panic i64 in 0..100 v = match (a) { ok w => w.value, err e => e.value };\n    panic i64 in 0..100 u = match (b) { some s => s.value, none => 0 };\n    ret v + u;\n}\n",
     [("import", "math", "math", RESLIB)], ""),
    ("a library that matches an interface declaring an enum",
     "enum Color { red, green, blue }\nngc Color pick() { ret Color.red; }\n",
     [("expect", "pal", "pal", ENUMLIB)], ""),
    ("a library whose enum case differs from its interface",
     "enum Color { red, green, pink }\nngc Color pick() { ret Color.red; }\n",
     [("expect", "pal", "pal", ENUMLIB)], "a case differs"),
    ("a library returning a result of an enum matches its interface",
     "enum FileError { notFound, denied, busy }\nngc result<panic i64 in 0..100, FileError> openf(panic i64 in 0..100 a) { if (a > 50) { ret err(FileError.denied); } ret ok(a); }\n",
     [("expect", "fs", "fs", FSLIB)], ""),
    ("str as a parameter and a return",
     "ngc str greet(read str name) { ret name; }\n",
     [("expect", "s", "s", "ngc str greet(read str name);\n")], ""),
    ("str imported and used",
     "import s { greet };\nngc str f(read str n) {\n    ret greet(n);\n}\n",
     [("import", "s", "s", "ngc str greet(read str name);\n")], ""),
    ("a byte buffer edited and an unsigned count returned",
     FE + "ngc result<panic u64, FileError> readH(i64 in 0..256 h, edit modulo u8[] buf) { ret ok(0); }\n",
     [("expect", "fsh", "fsh", FE + "ngc result<panic u64, FileError> readH(i64 in 0..256 h, edit modulo u8[] buf);\n")], ""),
    ("a ranged handle returned over a string path",
     FE + "ngc result<i64 in 0..256, FileError> openf(read str path, i64 in 0..64 mode) { ret ok(0); }\n",
     [("expect", "fso", "fso", FE + "ngc result<i64 in 0..256, FileError> openf(read str path, i64 in 0..64 mode);\n")], ""),
    ("a struct of unsigned fields across an interface",
     "struct fileInfo { panic u64 size; bool isDir; panic u64 mtime; }\nngc result<fileInfo, bool> stat(read str p) { ret err(false); }\n",
     [("expect", "fsi", "fsi", "struct fileInfo { panic u64 size; bool isDir; panic u64 mtime; }\nngc result<fileInfo, bool> stat(read str p);\n")], ""),
    ("a handle whose range differs from its interface",
     FE + "ngc result<i64 in 0..256, FileError> openf(read str path, i64 in 0..3 mode) { ret ok(0); }\n",
     [("expect", "fso", "fso", FE + "ngc result<i64 in 0..256, FileError> openf(read str path, i64 in 0..64 mode);\n")], "a parameter differs"),
    ("a return of str where the interface asks for a number",
     "ngc panic i64 in 0..100 greet(read str name) { ret 0; }\n",
     [("expect", "s", "s", "ngc str greet(read str name);\n")], "what it gives differs"),
    ("a byte buffer read where the interface edits it",
     FE + "ngc result<panic u64, FileError> readH(i64 in 0..256 h, read modulo u8[] buf) { ret ok(0); }\n",
     [("expect", "fsh", "fsh", FE + "ngc result<panic u64, FileError> readH(i64 in 0..256 h, edit modulo u8[] buf);\n")], "a parameter differs"),
]


# Each is a value, or is not, and the two parsers have to agree on which.
ODD = ["a < b + c", "a < b, c > d", "0x_1", "0b_1", "xs[() => { g(); }](1)", "[() => { g(); }, b]", "1_000", "1_", "_1", "1__0", "0x", "0xG", "0xAB_CD", "0b101", "0b102", "0b", "0b1_0", "12ab", "1.5", "1.5e3", "1.", ".5", "1..2", "'a'", "'ab'", "''", "'\\''", "'é'", "'\\u{1F600}'", "'\\u{}'",
       "'\\q'", '"a\\"b"', '"a\\q"', '"é\\u{e9}"', '"open', 'c"s"', 'c "s"', "`a${b}`", "`a\\`b`", "`a\nb`", "a-b", "a-1", "a--b", "a - b", "a-", "my-long-name", "a /* b */ + c", "a // b\n + c",
       "a /* b", "a >> 1", "a > > 1", "a >>> 1", "a |>> 1", "a <<| 1", "a <==> b", "a ==> b", "a => b", "a ~ b", "~~a", "!!a", "a $ b", "a # 1", "a#1#2", "a##b", "é", "a? ", "(a?)", "a?.b", "a ? b : c", "\ta\r\n"]


# The same for whole programs.
WHOLE = ["@THREE (for (;;))\nngc void f() { THREE { } }", "@S (1 + 2)\n@T (S * S)\nngc void f() { x = T * 3; }", "@BLOCK ({ a(); })\nngc void f() { BLOCK BLOCK }", "@SET (a = 1)\nngc void f() { SET; }",
         "@P (())\nngc void f() P { }", "ngc void f() { xs[() => { g(); }](1); }", "ngc void f() { xs[() => { g(); }] = 1; }", "ngc void f() { xs[() => { g(); }]++; }", "ngc void f() { a.b(() => { g(); }).c(1); }",
         "ngc void f() { a.b[c.d(1)].e(() => { ret; })?; }", "ngc void f() { x = y { }; }", "ngc Box f(Box a) { } struct Box { }", "ngc list<file> f(file a, read file b) { a.file(); }",
         "import a { Box, box, @BOX };\nngc Box f(a.Kind k) { x = a.Kind.one; y = BOX; }", "ngc void f() { lang nano { { } } { } }", "ngc void f() { lang nano { { } }", "ngc void f<T : A + B, U>(T a) { }", ""]

# Mistakes with a message of their own, and a part of it.
# Which functions a reverse block encrypts: one used only inside it is encrypted with it, and frc says when one that is used inside stays plain.
# Each program, and the functions frc has to say stay plain.
PLAIN = "this function is used inside reverse, and outside it or as a value too, so its code is not encrypted"
REGIONS = [
    ('ngc void g() { }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } }', []),
    ('ngc void g() { }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } g(); }', ["g"]),
    ('ngc void h() { }\nngc void g() { h(); }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } }', []),
    ('ngc void h() { }\nngc void g() { h(); }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } h(); }', ["h"]),
    ('ngc void h() { }\nngc void g() { h(); }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } }\nngc void e() { g(); }', ["g"]),
    ('ngc panic i64 g(panic i64 x) { ret x; }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { panic i64 fn(panic i64) v = g; panic i64 y = v(1); } }', ["g"]),
    ('ngc void g() { }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); reverse("ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100") { g(); } } }', []),
    ('ngc void g() { }\n$ reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } reverse("ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100") { g(); } }', ["g"]),
    ('ngc void g() { }\nngc panic i64 main() { reverse("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff") { g(); } ret 0; }', []),
]

TOLD = {"ngc void f() { i64 x = 3; }": "1:16: error: this does not say what happens to a number that does not fit", "void f() { }": "1:1: error: this function does not say where its memory is",
        "clamp i8 f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = a < b < c; }": "comparisons do not chain",
        "ngc void f() { if (a == b == c) { } }": "comparisons do not chain", "gc ngc void f() { }": "1:4: error: a function is gc or ngc, and not both",
        "hot ngc hot void f() { }": "1:9: error: this word is already", "ngc unbound void f() { }": "1:5: error: only a recursive function can be unbound",
        "recursive void f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = 3 +; }": "1:23: error: expected a value here, not ;",
        "ngc void f() {\n  if (a) b = 1;\n}": "2:10: error: expected { here, not b", "ngc void f() { x = 1 ": "expected ; here, not the end of the file", "ngc void f() { x = 'ab'; }": "not one character",
        "ngc void f() { x = \"ab; }": "no closing", "@A (1)\n@A (2)": "2:2: error: this label is already defined", "@A ()\n": "this label has no value",
        "@N (3 +)\nngc void f() {\n  x = N;\n}": "3:7: error: expected a value here, not )"}


# Wrong names and types: the source, and a part of what is said. $ stands for a function's start, ngc void f() {
WRONG = {
    "$ x = 1; }": "1:16: error: this name is not declared: x", "$ panic i64 a = b; }": "not declared: b", "$ g(); }": "1:16: error: this function is not declared: g",
    "$ panic i64 a = 1; panic i64 a = 2; }": "1:43: error: this name is already taken: a", "$ panic i64 f = 1; }": "already taken: f",
    "global { ngc bool g; } $ bool g = true; }": "already taken: g", "$ { panic i64 a = 1; } a = 2; }": "not declared: a", "$ for (panic i64 i = 0; i < 3; i++) { } i = 1; }": "not declared: i",
    "ngc void g(panic i64 a, bool a) { }": "already taken here", "struct P { bool a; bool a; }": "already taken here", "struct P { P p; }": "a struct cannot hold itself",
    "$ P p = 0; } struct P { bool a; }": "", "ngc P g() { P p = 0; ret p; } struct P { bool a; }": "this type is not declared above here",
    "$ panic i64 a = true; }": "this is bool, and goes to panic i64", "struct P { panic i64 x; panic i64 y; } $ P p = P { y: 2, x: 1 }; P q = P { x: p.y, y: p.x, }; }": "", "struct P { panic i64 x; panic i64 y; } $ P p = P { x: 1 }; }": "this leaves out the field y: a struct literal gives every field", "struct P { panic i64 x; panic i64 y; } $ P p = P { x: 1, y: 2, x: 3 }; }": "this field is given twice", "struct P { panic i64 x; panic i64 y; } $ P p = P { x: 1, y: 2, z: 3 }; }": "P has no field of this name", "struct P { panic i64 x; panic i64 y; } $ P p = P { x: 1, y: true }; }": "this is bool, and goes to panic i64", "struct R { panic i64 in 1..10 v; } $ R r = R { v: 12 }; }": "does not fit in panic i64 in 1..10", "enum E { a } $ E e = E { }; }": "only a struct is written with its fields, and this is E", "struct G<T> { T v; } $ G<panic i64> g = G { v: 1 }; }": "G takes types: write them after it", "struct G<T> { T v; } $ G<panic i64> g = G<panic i64> { v: 1 }; }": "", "struct P { panic i64 x; panic i64 y; } ngc option<P> g() { ret none; } $ P p = g(){P {x: 0, y: 0}}; }": "a struct literal in a fallback is in parentheses", "struct P { panic i64 x; panic i64 y; } ngc option<P> g() { ret none; } $ P p = g(){(P {x: 0, y: 0})}; }": "", "$ bool a = 1; }": "this is a number, and goes to bool", "$ panic i64 a = 1; panic i32 b = a; }": "this is panic i64, and goes to panic i32. Cast it with as",
    "$ panic i64 a = 1; panic u8 b = 2; bool c = a < b; }": "these two do not go together: panic i64 and panic u8. Cast one with as", "$ panic i64 a = 1; if (a) { } }": "a condition is a bool, and this is panic i64",
    "$ if (1) { } }": "a condition is a bool, and this is a number", "$ bool a = true + 1; }": "this has to be an integer, and is bool", "$ bool a = not 1; }": "this has to be a bool, and is a number", "$ bool a = 1 and true; }": "this has to be a bool, and is a number",
    "$ panic u8 a = 256; }": "this number does not fit in panic u8", "$ panic i8 a = -128; }": "does not fit in panic i8", "$ modulo i8 a = -128; }": "", "$ modulo u8 a = 256; }": "does not fit in modulo u8", "$ panic u8 a = -1; }": "does not fit",
    "$ i64 in 0..10 a = 10; }": "does not fit in i64 in 0..10", "$ i64 in 0..10 a = 9; a = a + 100 - 100; }": "", "$ i64 in 0..10 a = 9; a = a + 100; }": "this is not proved to be inside i64 in 0..10", "$ panic i64 a = 9223372036854775808; }": "does not fit in panic i64", "$ modulo u64 a = 18446744073709551615; }": "",
    "$ modulo u64 a = 18446744073709551616; }": "this number does not fit in modulo u64", "$ panic u8 a = 1; a = a + 300; }": "1:40: error: this number does not fit in panic u8", "$ panic i64 a = 5 / 0; }": "this divides by zero",
    "$ clamp i16 a = 1; modulo i16 b = 2; bool c = a + b > 0; }": "these have different overflow modes, and nothing says which one to use", "$ clamp i16 a = 1; modulo i16 b = 2; panic i16 c = a + b; }": "",
    "$ clamp i16 a = 1; modulo i16 b = 2; bool c = a < b; }": "different overflow modes", "$ clamp i16 a = 1; modulo i16 b = 2; panic u8[9] x = 0; x[a + b] = 1; }": "different overflow modes",
    "$ clamp i16 a = 1; modulo i16 b = 2; panic i64 c = (a + b) as i64; }": "different overflow modes", "$ i64 in 5..5 a = 5; }": "this range is empty", "$ panic u8 in 0..300 a = 5; }": "this range does not fit in its type",
    "$ panic i64 n = 3; panic u8[n] a = 0; }": "this has to be a number known when the program is compiled", "$ panic u8[0] a = 0; }": "an array's length is from 1", "$ panic u8[] a = 0; }": "length can be left out only", "@N (2)\n$ panic u8[N * N - 1] a = 0; a[2] = 1; }": "",
    "@N (2)\n$ panic u8[N * N - 1] a = 0; a[3] = 1; }": "this is outside the array, whose length is 3", "$ panic u8[3] a = 0; a[true] = 1; }": "this has to be an integer, and is bool", "$ panic u8 a = 0; a[0] = 1; }": "only an array has elements, and this is panic u8",
    "ngc void f(strict secret modulo u8[..64] a) { }": "", "ngc void f(lazy secret modulo u8[..64] a) { }": "a public maximum [..N] needs a strict secret", "ngc void f(modulo u8[..64] a) { }": "a public maximum [..N] is only for a secret array", "ngc void f(strict secret modulo u8[..0] a) { }": "a public maximum is from 1 to a billion",
    "$ i64 in 1..5[3] a = 0; }": "this cannot be cleared: a range in it leaves 0 out", "global { ngc i64 in 1..5 a; }": "this range leaves 0 out", "global { ngc i64 in 1..5 a = 1; }": "", "global { ngc panic i64 a = 1; ngc panic i64 b = a; }": "a global starts as a constant",
    "struct P { bool a; } $ P p = 0; p.b = true; }": "P has no b", "struct P { bool a; } $ P p = 0; p.a = 3; }": "this is a number, and goes to bool", "struct P { bool a; } struct Q { bool a; } $ P p = 0; Q q = p; }": "this is P, and goes to Q",
    "struct P { i64 in 2..3 a; } $ P p = 0; }": "leaves 0 out", "$ panic u8[3] a = 0; panic u8[4] b = a; }": "this is panic u8[3], and goes to panic u8[4]", "$ ret 1; }": "this function is void", "ngc panic i64 g() { ret; }": "so ret needs a value",
    "ngc panic i64 g() { ret true; }": "this is bool, and goes to panic i64", "ngc panic i64 g(panic i64 a) { ret if (a) 1 else 2; }": "a condition is a bool", "ngc clamp i64 g() { unbound ret if (true) 1; }": "this can give Undefined",
    "$ panic u8 a = true ? 1 : 2; }": "", "$ panic u8 a = true ? 1 : 300; }": "1:40: error: this number does not fit in panic u8", "$ panic u8 a = (true ? 1 : true ? 300 : 2); }": "does not fit in panic u8", "$ bool a = true ? 1 : 2; }": "this is a number, and goes to bool",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b => { } } }": "this match does not name every case: c",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b => { } c => { } else => { } } }": "a match names every case, and has no else",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { v.x = 1; } b => { } c => { } } }": "this was lent to read, so it cannot be written",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b w => { } c => { } } }": "this case has nothing in it to give a name to",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v if (v.x > 1) => { } b => { } c => { } } }": "this match does not name every case: a",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { F.z => { } } }": "this is not the enum of the value matched",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { E q = E.a(1, 2); }": "a has 1 value, and is given 2",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { panic i64 y = 1; y = a; }": "more than one enum has a case of this name",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { E q = z; }": "this is F, and goes to E",
    "ngc option<panic i64> f() { ret none; } ngc panic i64 g() { panic i64 x = f()?; ret x; }": "? gives none back, so the function gives an option",
    "ngc option<panic i64> f() { ret none; } ngc result<panic i64, str> g() { panic i64 x = f()?; ret ok(x); }": "? gives none back, so the function gives an option",
    "ngc result<panic i64, str> f() { ret ok(1); } ngc result<panic i64, panic u8> g() { panic i64 x = f()?; ret ok(x); }": "? gives the err back, which is str, and the function's err is panic u8",
    "ngc panic i64 g() { panic i64 x = 3?; ret x; }": "? is for an option or a result",
    "ngc throws(str) void g() { throw \"a\"; } ngc void f() { g(); }": "this can throw str, which nothing catches",
    "ngc void f() { throw \"a\"; }": "this can throw str, which nothing catches",
    "ngc throws(str) void main() { }": "main cannot throw",
    "ngc void f() { try { } catch (str e) { } catch (str d) { } }": "an earlier catch has this type",
    "ngc throws(str) void f() { throw 3; }": "no catch or throws here takes an integer",
    "ngc throws(str, str) void f() { }": "this type is already said to be thrown",
    "ngc void f() { bool b = true; over(b, modulo); }": "over is for an integer, or an array of them",
    "ngc void f() { over(q, modulo); }": "over is for a variable",
    "ngc void f() { P p = 0; over(p.b, modulo); } struct P { modulo i16 a; bool b; }": "over is for an integer, or an array of them",
    "ngc void f() { P p = 0; over(p.z, modulo); } struct P { modulo i16 a; }": "P has no z",
    "ngc void f() { P p = 0; over(p.q.a, modulo); } struct Q { modulo i16 a; } struct P { Q q; }": "over on this: it changes a variable or a field of one",
    "ngc void f() { again: f(); goto again; }": "a goto back is a loop, so it ends",
    "ngc void f() { goto nowhere; }": "there is no label of this name in the function",
    "ngc void f() { unbound goto later; later: f(); }": "a goto forward is not a loop",
    "ngc void f() { panic i64 x = 0; x: f(); }": "this name is already taken: x",
    "ngc void f() { panic i8 a = 1; panic u16 b = a as bits u16; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "ngc void f() { panic i8 in 0..9 a = 1; panic u8 b = a as bits u8; }": "a bit cast is from a type whose every bit pattern is a value",
    "ngc void f() { panic u8 b = 3 as bits u8; }": "a number has no bits of its own",
    "struct P { panic i64 x; } $ P p = 0; panic i64 b = p as bits panic i64; }": "not a struct",
    "ngc void f() { panic i8 in 0..9[4] a = 0; panic u8 b = a as bits u8; }": "a bit cast is from an integer, a float, or an array of them",
    "ngc void f() { panic u8[2] a = 0; panic u32 b = a as bits u32; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "struct P { panic i64 x; } trait A { ngc panic i64 f(read self); } impl A for P { } $ }": "this impl has no f, which the trait has",
    "struct P { panic i64 x; } trait A { ngc panic i64 f(read self); } impl A for P { ngc panic i64 f(edit self) { ret 1; } } $ }": "this is not as the trait has it",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } } $ P p = 0; panic i64 y = p.g(); }": "P has no method g",
    "struct P { panic i64 x; } struct Q { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } } $ Q q = 0; panic i64 y = q.f(); }": "Q has no method f",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } ngc panic i64 f(read self) { ret 2; } } $ }": "this type already has a method of this name",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(panic i64 a, read self) { ret 1; } } $ }": "self is the first parameter",
    "ngc panic i64 g(read self) { ret 1; } $ }": "self is a parameter of a method, in an impl or a trait",
    "struct P { panic i64 x; } impl P { ngc void g(read self) { self.x = 2; } } $ }": "this was lent to read, so it cannot be written",
    "ngc void f() { f32 a = 1.5; modulo u64 b = a as bits modulo u64; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "ngc void f() { f64 a = 2.7; panic i64 b = a as panic i64; }": "a float becomes an integer with round(x, way), which says how",
    "ngc void f() { f64 a = 2.7; panic i64 b = round(a); }": "round takes a float and the way to round it",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i64 y = m(3, 4); }": "the arguments do not give T a type: write the types, as in m<T>(...)",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i16 a = 1; clamp i64 b = 2; clamp i64 y = m(a, b); }": "the arguments give T two types",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i64 y = m<clamp i64, bool>(3, 4); }": "m takes 1 type",
    "ngc clamp i64 g() { ret 1; } $ clamp i64 y = g<bool>(); }": "this function is not generic, so it takes no types",
    "ngc T m<T, T>(T a) { ret a; } $ }": "this type parameter is named twice",
    "struct S { clamp i64 x; } ngc T m<T : S>(T a) { ret a; } $ }": "a type parameter is bound by a trait, and this is not one",
    "struct S { clamp i64 x; } trait A { ngc clamp i64 f(read self); } impl A for S { ngc clamp i64 f(read self) { ret 1; } } ngc clamp i64 g<T : A>(read T x) { ret x.f(); } $ clamp i64 y = 3; clamp i64 z = g(y); }": "a type given for T does not implement A",
    "struct P<A, B> { A a; B b; } $ P p = 0; }": "P takes types: write them after it, as in P<T>",
    "struct P<A, B> { A a; B b; } $ P<bool> p = 0; }": "P takes 2 types",
    "struct L<T> { L<T> next; } $ L<bool> l = 0; }": "a struct cannot hold itself",
    "$ list<panic i64> xs = [1]; for (panic i64 x in xs) { xs.push(x); } }": "a loop over xs walks it as it is, so nothing in it can change how many elements it has",
    "ngc void g(edit list<bool> xs) { } $ list<bool> xs = []; for (bool x in xs) { g(xs); } }": "nothing in it can change how many elements it has",
    "ngc void g(list<bool> xs) { }": "",
    "struct S { list<bool> xs; }": "",
    "ngc list<bool> g() { list<bool> xs = []; ret xs; }": "",
    "$ list<bool> xs = []; list<bool> ys = []; xs = ys; }": "",
    "$ list<bool> xs = 0; }": "a list starts with its elements, as in = [1, 2], or = [] for none",
    "$ list<str> xs = []; }": "",
    "$ list<list<bool>> xs = []; }": "", "$ list<list<bool>> xs = []; for (list<bool> x in xs) { } }": "walk them with for (edit ...)",
    "$ list<bool, bool> xs = []; }": "list has one type: list<T>",
    "$ list<bool> xs = [1]; }": "goes to bool",
    "$ list<panic i64> xs = [1, 2]; panic i64 x = xs[0]; }": "a list has no [], so read an element with get, as in xs.get(0)",
    "$ list<bool> xs = []; xs.push(1); }": "goes to bool",
    "$ list<bool> xs = []; for (panic i64 x in xs) { } }": "the elements are bool, and this is panic i64",
    "ngc void g(read list<bool> xs) { xs.clear(); }": "this was lent to read",
    "$ list<bool> xs = []; option<bool> o = xs.get(); }": "get takes 2 arguments, and is given 1",
    "$ map<panic i64, bool> m = 0; for (panic i64 k, bool v in m) { m.set(k, v); } }": "a loop over m walks it as it is",
    "$ map<panic i64, bool> m = 0; for (edit panic i64 k, bool v in m) { } }": "", "ngc void g(read map<panic i64, bool> m) { for (edit panic i64 k, bool v in m) { } }": "this was lent to read",
    "$ map<panic i64, bool> m = 0; for (panic i64 k, panic i64 v in m) { } }": "the keys and values are panic i64 and bool, and these are panic i64 and panic i64",
    "$ list<bool> xs = []; for (panic i64 k, bool v in xs) { } }": "for (K k, V v in m) walks a map, and this is list<bool>",
    "$ map<str, bool> m = 0; }": "", "$ panic i64[2] a = [1, 2, 3]; }": "this has 3 elements, and the array 2", "$ panic i64[2] a = 0; sort(a, fast); }": "after what is sorted come a method", "$ panic i64[2] a = 0; sort(a, count); }": "count sorts integers in a range", "$ panic i64[2] a = 0; sort(a, desc, desc); }": "this was said already", "ngc void s(edit modulo i64[] a) { sort(a, merge); }\nngc panic i64 main() { ret 0; }": "this can throw Undefined, which nothing catches", "$ panic i64[2] a = 0; panic i64[2] b = 0; b = sorted(a); }": "a sorted copy that is not the value of a declaration",
    "$ reverse(32) { } }": "a number is not where a key comes from", "$ reverse(f) { } }": "this is not where a key comes from", "$ reverse(disk(\"k\")) { } }": "this is not where a key comes from",
    "$ reverse(env(1)) { } }": "this provider takes one text in quotes", "$ reverse(file()) { } }": "this provider takes one text in quotes", "$ reverse(server(\"a\", \"b\")) { } }": "this provider takes one text in quotes",
    "$ reverse(prompt(1)) { } }": "prompt takes nothing, or the text to ask with", "$ reverse(from()) { } }": "from takes the value the key is made from", "$ reverse(from(x)) { } }": "not declared: x",
    "$ reverse(env(\"K\")) { } }": "this can throw Undefined, which nothing catches", "$ reverse(\"00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff\") { x = 1; } }": "not declared: x", "$ reverse(\"00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff\") { } }": "",
    "$ reverse(\"k\") { } }": "a key written in the program is 64 hex digits", "$ reverse(\"00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff0\") { } }": "a key written in the program is 64 hex digits", "$ reverse(\"00112233445566778899aabbccddeeff00112233445566778899aabbccddeefg\") { } }": "a key written in the program is 64 hex digits",
    "ngc throws(Undefined) void f() { reverse(file(\"k.key\")) { g(); } }\nngc void g() { }": "", "$ try { reverse(env(\"K\")) { reverse(prompt(\"key?\")) { } } } catch (Undefined) { } }": "",
    "$ modulo u64 s = 1; try { reverse(from(s)) { reverse(token(\"t\")) { reverse(server(\"k.example\")) { } } } } catch (Undefined) { } }": "",
    "$ map<f64, bool> m = 0; }": "frc cannot compile this yet: a map whose keys are not integers",
    "$ map<bool, str> m = 0; }": "",
    "$ map<bool> m = 0; }": "map has two types: map<K, V>",
    "$ map<bool, bool> m = [true]; }": "a map starts with its entries, as in = { 1: 2 }, or = 0 for none",
    "$ map<bool, bool> m = { true: 1 }; }": "goes to bool",
    "$ map<bool, bool> m = 0; m.push(true); }": "map<bool, bool> has no method push",
    "$ map<bool, bool> m = 0; map<bool, bool> n = 0; m = n; }": "",
    "struct S { map<bool, bool> m; }": "",
    "global { ngc map<bool, bool> g; }": "", "$ goto inside; { list<panic i64> xs = []; inside: xs.clear(); } }": "this goes to where an arena, a list or a map is",
    "ngc void g(map<bool, bool> m) { }": "", "ngc list<bool> made() { list<bool> xs = []; ret xs; } ngc void g(list<bool> xs) { } $ g(made()); }": "a list or a map given back is put in a variable",
    "ngc map<bool, bool> g() { map<bool, bool> m = 0; ret m; }": "",
    "$ list<map<bool, bool>> xs = []; }": "", "$ list<list<bool>> xs = []; bool g = match (xs.get(0)) { some v => true, none => false, }; }": "reading out of a list or a map an element with lists or maps in it",
    "ngc void g(read map<bool, bool> m) { m.set(true, false); }": "this was lent to read",
    "$ map<bool, bool> m = 0; bool b = m.get(true); }": "goes to bool",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 y = a(1); }": "this is future<panic i64>, and goes to panic i64",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ a(1); }": "this future is never awaited: await f(...), or keep it as future<T> x = f(...) and await x",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); }": "this future is never awaited: await it in the block it is made in",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); panic i64 p = await x; panic i64 q = await x; }": "this future is awaited already, and a future is awaited once",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); for (i64 in 0..3 i = 0; i < 2; i++) { panic i64 p = await x; } }": "a future is awaited in the block it is made in, not in a loop, an if or a block inside it",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); if (true) { panic i64 p = await x; } }": "a future is awaited in the block it is made in",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); future<panic i64> y = x; panic i64 p = await x; }": "a future starts as a call to an async function: future<T> x = f(...)",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x; }": "a future starts as a call to an async function",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc panic i64 b(panic i64 x) { ret x; } $ future<panic i64> x = b(1); }": "this is panic i64, and goes to future<panic i64>",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1) else { ret; }; panic i64 p = await x; }": "making a future cannot fail, so it needs no else",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 p = await 3; }": "await waits for a future: a future<T> variable, or a call to an async function",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc panic i64 b(panic i64 x) { ret x; } $ panic i64 p = await b(1); }": "await waits for a future, and this is not a call to an async function",
    "async ngc void v() { } $ panic i64 p = await v(); }": "this future gives nothing",
    "async ngc void v() { } async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64[2] r = await all(a(1), v()); }": "all gives an array, so its futures give one type, and this gives void after panic i64",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64[2] r = await all(); }": "all waits for one future or more",
    "async ngc panic i64 a(panic i64 x) { ret x; } struct S { future<panic i64> f; }": "a future is kept only in a variable of the function that makes it, so it is not in a struct",
    "async ngc panic i64 a(panic i64 x) { ret x; } global { ngc future<panic i64> g; }": "so it is not a global",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc future<panic i64> g() { ret a(1); }": "a function gives a future when it is async: async T f(...) gives future<T>",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc void g(future<panic i64> f) { }": "a future is awaited by the function that makes it, so it is not given to another",
    "$ future<panic i64, bool> x; }": "future has one type: future<T>",
    "$ future<str> x; }": "frc cannot compile this yet: a future of what is not a word",
    "async ngc void main() { }": "main is not async: the program ends when main does",
    "async ngc throws(bool) void g() { throw true; }": "an async function that throws says wait async",
    "wait async ngc void g() { }": "wait and err say where a throw comes out, and this function throws nothing: say async alone",
    'wait async ngc throws(str) void g() { throw "a"; }': "frc cannot compile this yet: an async function that throws what is not a word",
    'async ngc str g() { ret "a"; }': "frc cannot compile this yet: an async function that gives what is not a word",
    "async ngc void g(read str s) { }": "frc cannot compile this yet: an async function given more than words",
    "async ngc void v() { } $ spawn v(); }": "spawn starts a function that is not async",
    "wait async ngc throws(bool) void g() { throw true; } $ await g(); }": "this can throw bool, which nothing catches",
    "err async ngc throws(bool) void g() { throw true; } async ngc void v() { } $ future<void> x = g(); await v(); await x; }": "1:108: error: this can throw bool",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 p = a(1){3}; }": "a call to an async function gives a future, which has no fallback: await it",
    "$ chan<bool> a = 0; }": "this is a number, and goes to chan<bool>",
    "$ chan<bool> a; }": "a channel starts as channel(n), which holds n values, or channel(), which holds none",
    "$ chan<str> a = channel(1); }": "frc cannot compile this yet: a channel of what is not a word",
    "$ chan<bool, bool> a = channel(1); }": "chan has one type: chan<T>",
    "$ panic i64 n = 3; chan<bool> a = channel(n); }": "frc cannot compile this yet: a channel whose capacity is not a number from 0 to 65536 written there",
    "$ chan<bool> a = channel(1, 2); }": "channel takes one number, how many values it holds",
    "$ chan<bool> a = channel(1) else { ret; }; }": "making a channel cannot fail, so it needs no else",
    "$ chan<bool> a = channel(1); a = channel(2); }": "frc cannot compile this yet: channel(n) outside a declaration",
    "$ chan<bool> a = channel(1); a.send(1); }": "this is a number, and goes to bool",
    "$ chan<bool> a = channel(1); panic i64 b = a.recv(); }": "this is bool, and goes to panic i64",
    "struct S { chan<bool> c; }": "frc cannot compile this yet: a channel or a thread in a struct",
    "global { ngc chan<bool> g; }": "frc cannot compile this yet: a global channel or thread",
    "ngc chan<bool> g() { chan<bool> c = channel(); ret c; }": "frc cannot compile this yet: a function that gives a channel or a thread",
    "$ thread<void> t; }": "1:29: error: a thread starts as spawn f(...)",
    "$ thread<str> t = spawn g(); } ngc str g() { ret \"a\"; }": "frc cannot compile this yet: a thread that gives back what is not a word",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<bool> t = spawn w(c); }": "w gives void, and the thread is thread<bool>",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<void> t = spawn w(c, c); }": "w takes 1 argument, and is given 2",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<void> t = spawn w(c) else { ret; }; }": "starting a thread cannot fail, so it needs no else",
    "ngc void g(read str s) { } $ spawn g(\"a\"); }": "frc cannot compile this yet: giving a thread more than words",
    "ngc void g(edit panic i64 x) { } $ panic i64 a = 0; spawn g(a); }": "frc cannot compile this yet: giving a thread more than words",
    "host void h() = 1; $ spawn h(); }": "spawn starts a function of the program",
    "$ spawn () => { }; }": "frc cannot compile this yet: spawn with a closure",
    "global { ngc panic i64 count = 0; } ngc void h() { panic i64 a = count; } ngc void g() { h(); } $ spawn g(); }": "a thread shares nothing but its channels, and g or what it calls uses the global count",
    "ngc throws(str) void g() { throw \"a\"; } $ spawn g(); }": "frc cannot compile this yet: spawning a function that throws",
    "ngc void g<T>(T a) { } $ spawn g(1); }": "frc cannot compile this yet: spawning a generic function",
    "$ join(5); }": "join waits for a thread, and this is a number",
    "$ join(); }": "join takes one thread",
    "ngc void f() { f64 a = 2.7; panic i64 up = 1; panic i64 b = round(a, up); }": "this is not a way to round",
    "ngc void f() { panic i64 a = 2; panic i64 b = round(a, floor); }": "round is for a float",
    "ngc void f() { bool a = true; panic i64 b = bitSize(a, a); }": "this takes one value",
    "enum S { a(panic i64 x), b } ngc void f(read S s) { panic i64 n = s as panic i64; }": "only an enum whose cases hold nothing has numbers for as",
    "enum C { a, b = 2 } ngc void f(read C s) { panic u8 n = s as u8; }": "a has no number, so as gives Undefined for it, which u8 cannot hold",
    "enum C { a = 300 } ngc void f(read C s) { panic u8 n = s as u8; }": "a is 300, which does not fit in u8",
    "enum S { a(panic i64 x), b } ngc void f(read S s) { switch (s) { default: { } } }": "a switch is on an integer, a bool, a str or an enum whose cases hold nothing",
    "ngc panic i64 in 0..9 g() { ret 1; } ngc void f() { panic i64 a = g(){1}; }": "this call always gives a value, so it has no fallback",
    "ngc result<panic i64, str> g() { ret ok(1); } ngc void f() { result<panic i64, str> a = g(){err \"x\"}; }": "{err ...} makes a none an err",
    "ngc option<panic i64> g() { ret none; } ngc void f() { panic i64 a = g(){bool true}; }": "the fallback is what the call gives, which is panic i64",
    "ngc option<panic i64> g() { ret none; } ngc void f() { panic i64 a = g(){true}; }": "this is bool, and goes to panic i64",
    "ngc throws(str) void g() { throw \"a\"; } ngc void f() { try { g(); } catch (str e) { g(); } }": "this can throw str, which nothing catches",
    "$ break switch; }": "this is not inside a switch", "$ fallthrough; }": "fallthrough is the last statement of a case's block",
    "$ panic i64 a = 1; switch (a) { case 1: { fallthrough; a = 2; } } }": "fallthrough is the last statement", "$ bool b = true; switch (b) { case 1..2: { } } }": "only integers have ranges",
    "$ panic i64 a = 1; panic i64 b = switch (a) { case 1 => 2 }; }": "has default or else", "$ panic i64 a = 1; switch (a) { case true: { } } }": "this is bool, and goes to panic i64",
    "$ panic i64 a = 1; panic i64 b = 1 + switch (a) { case 1 => 2, else => 3 }; }": "this kind of expression",
    "$ break; }": "this is not inside a loop", "$ while (true) { break a; } }": "no loop around this has that name", "$ a: while (true) { } while (true) { break a; } }": "no loop around this has that name", "$ a: while (true) { a: while (true) { } } }": "already taken: a",
    "$ unbound while (true) { if (true) { continue; } } }": "", "$ panic u8 a = 1 else { ret; }; }": "panic u8 is never Undefined", "$ panic i64 a = 1 skip; }": "which this function's type does not have", "ngc panic i64 g() { panic i64 a = 1 skip; ret a; }": "",
    "ngc void g(panic i64 a) { } $ g(); }": "g takes 1 argument, and is given 0", "ngc void g(panic i64 a) { } $ g(true); }": "this is bool, and goes to panic i64", "ngc void g(panic i64 a) { } $ panic i64 x = g(1); }": "this is void, and goes to panic i64",
    "ngc void g(edit panic i64 a) { } $ g(1); }": "only a variable, or part of one, can be lent", "ngc void g(edit panic i64 a) { } $ clamp i64 x = 1; g(x); }": "this is clamp i64, and is lent as panic i64", "ngc void g(read panic i64 a) { } $ clamp i64 x = 1; g(x); }": "this is clamp i64, and is lent as panic i64", "ngc void g(read clamp i64 a) { } $ panic i64 in 0..9 x = 1; g(x); }": "",
    "ngc void g(read panic i64 a) { a = 1; }": "this was lent to read, so it cannot be written", "ngc void g(edit bool a) { } ngc void h(read bool a) { g(a); }": "this was lent to read, so it cannot be lent to edit",
    "ngc void g(read panic u8[] a) { } $ panic u8[3] x = 0; g(x); g(\"hi\"); }": "", "ngc void g(read panic i8[] a) { } $ g(\"hi\"); }": "text goes only to read u8[]", "$ panic i8[5] c = c\"hello\"; }": "this C string takes 6 bytes with the 0 at its end, and the array has 5", "$ panic i8[6] c = c\"hello\"; panic i8[9] d = c\"h\\u{e9}\"; }": "", "$ panic u8[6] c = c\"hello\"; }": "a C string is an i8 array ending in 0, and goes to panic u8[6]", "ngc void g(read panic u8[3] a) { } $ panic u8[4] x = 0; g(x); }": "is lent as panic u8[3]",
    "$ f = 1; }": "this is not a variable", "$ panic i64 a = 1; a(); }": "this is not a function", "$ void a; }": "void is only for a function", "host void a() = 1; host void b() = 1;": "this capability already has a name", "host void a(i64 in 0..3 x) = 1;": "a host cannot keep a range",
    "host bool a() = 1;": "", "host modulo u8 a() = 1;": "", "host str a() = 1;": "", "host f64 a() = 1;": "", "host panic u8[2] a() = 1;": "", "host result<panic i64, str> a(read str q) = 1;": "",
    "struct P { panic i32 x; clamp i64 in 0..5 y; } host P a() = 1;": "", "host option<panic i64>[2] a() = 1;": "", "host str[3] a(panic i64 k) = 1;": "",
    "host f32 a() = 1;": "a host gives an integer, an f64, a bool, a str, a fixed array, a struct, an enum or nothing", "host list<panic i64> a() = 1;": "a host gives an integer, an f64",
    "host panic i128 a() = 1;": "a host gives an integer, an f64", "host panic u4[2] a() = 1;": "a host gives an integer, an f64", "host panic i64 in 0..3 a() = 1;": "a host cannot keep a range",
    "host str a(edit modulo u8[] o) = 1;": "a host that gives back more than a word cannot also be lent something to edit", "host modulo i64 a(edit modulo u8[] o) = 1;": "",
    "$ bool a = true; a++; }": "only an integer can be counted", "$ f() + 1; }": "expected", "$ future<bool> a = 0; }": "a future starts as a call to an async function", "trait T<U> { }": "frc cannot compile this yet: a trait with type parameters", "enum E<T> { a }": "frc cannot compile this yet: generic enums", "$ panic u8[2] a = 0; panic i128 b = 1; a[b] = 1; }": "frc cannot compile this yet: an index in i128 to u256",
    # Pointers, alloc and arenas
    "$ panic i64 x = 1; panic i64 * p = &x; }": "only a global, or part of one, has an address", "gc void g() { panic i64[] * p = alloc<panic i64>(2) else { ret; }; free(p); }": "free is for ngc",
    "global { ngc panic i64 g; } $ panic i64 * p = &g; free(p); }": "free takes what alloc gives", "ngc void g(panic i64 * p) { panic i64 v = *p else { ret; }; }": "could be Undefined, and is followed",
    "$ panic i64[] * p = alloc<panic i64>(2) else { ret; }; *p = 1; }": "write one of them, like p[i] = v", "global { ngc arena a; } gc void g() { a.reset(); }": "reset is for ngc",
    "ngc void g() { } $ panic i64[] * p = alloc<panic i64>(2) else { ret; }; g(); p[0] = 1; }": "could be Undefined, and is followed", "ngc void g(panic i64 * p, panic i64 * q) { if (p == q) { } }": "could be Undefined, and is compared",
    "$ panic i64[] * p = alloc<str>(2) else { ret; }; }": "this is ptr<str[]>, and goes to ptr<panic i64[]>", "$ panic i64[] * p = alloc<panic i64>(2) else { ret; }; p[2] = 1; }": "not proved to be inside the array",
    "$ arena a; }": "", "struct B { arena a; }": "an arena in a struct", "ngc void g(arena a) { }": "an arena is lent with edit", "global { ngc arena a; } $ arena b = a; }": "an arena starts empty",
    "ngc void g(edit arena a) { a.reset(); }": "", "ngc bool g(panic i64 * p, panic i64 * q) { ret p == q; }": "could be Undefined, and is compared",
    "ngc bool g(panic i64 * p, panic i64 * q) { if (p is Undefined or q is Undefined) { ret false; } ret p == q; }": "", "ngc bool g(panic i64 * p, panic i64 * q) { ret p < q; }": "compared only with ==",
    "ngc void g(panic i64 * p) { pin(p); }": "could be Undefined, and is pinned", "ngc void g(panic i64 x) { pin(x); }": "only a pointer is pinned", "$ f64 s = scatter(1); }": "scatter takes nothing", "$ f64 s = scatter(); }": "",
    "ngc void g(edit panic i64 x) { defrag(); }": "not called where something is lent", "ngc void g() { defrag(); } ngc void h() { g(); } ngc void k(read str s) { h(); }": "this could call defrag",
    "$ defrag(3); }": "defrag takes nothing, or an arena", "$ goto inside; { arena a; inside: a.reset(); } }": "this goes to where an arena, a list or a map is, past where it starts", "global { ngc arena a; } $ defrag(a); defrag(); }": "",
    "global { ngc arena a; ngc arena b; } $ a = b; }": "an arena is not written", "ngc void g(panic i64 * q) { *q = 1; }": "could be Undefined, and is written through",
    "ngc panic i64 h() { ret 1; } ngc void g(panic i64 * q) { if (q is Undefined) { ret; } *q = h(); }": "is written through", "ngc void g(panic i64 * q) { if (q is Undefined) { ret; } *q = 2; }": "",
    "struct P { panic i64 x; } ngc panic i64 h() { ret 1; } ngc void g(P * q) { if (q is Undefined) { ret; } q.x = h(); }": "is followed", "struct P { panic i64 x; ptr<P> next; }": "",
    "ngc void g(i64 in 0..9 n) { panic i64[] * p = alloc<panic i64>(n) else { ret; }; panic i64 * q = p; }": "could have no elements", "$ panic i64[] * p = alloc<panic i64>(4) else { ret; }; panic i64 * q = p; }": "", "$ panic i64[] * p = alloc<panic i64>(4) else { ret; }; if (p.len > 0) { panic i64 * q = p; } }": "",
    "$ str s = \"a,b\"; list<str> p = s.split(\",\"); }": "", "$ str[2] a = [\"a\", \"b\"]; str j = a.join(\", \"); }": "",
    "$ str s = \"a,b\"; panic i64 n = s.split(\",\").len; }": "the list split gives is put in a variable", "$ list<str> p = \"a\".split(1); }": "this has to be a str, and is a number",
    "$ list<str> p = \"a\".split(); }": "this method takes 1 argument", "$ list<str> p = \"a\".split; }": "this is a method: write () after it",
    "$ list<panic i64> p = \"a\".split(\" \"); }": "this is list<str>, and goes to list<panic i64>", "$ list<str> xs = [\"a\"]; str j = xs.join(\",\"); }": "join on a list<str>",
    "$ panic i64[2] a = [1, 2]; str j = a.join(\",\"); }": "join is for an array of str, and this is panic i64[2]", "$ str j = \"abc\".join(\",\"); }": "join is for an array of str, and this is a str",
    "ngc void g(read str[] a) { str j = a.join(\",\"); }": "join on an array whose length is not known here",
    "$ modulo u32 h = hash(\"a\", crc32); modulo u64 k = hash(h, siphash); }": "", "$ modulo u64 h = hash(\"a\", md5); }": "this name is not declared: md5",
    "$ modulo u64 h = hash(\"a\"); }": "hash takes a value and its method", "$ modulo u64 h = hash(\"a\", fnv1a, fnv1a); }": "hash takes a value and its method",
    "$ modulo u64 h = hash(1, fnv1a); }": "this number has no type", "$ modulo u32 h = hash(\"a\", fnv1a); }": "this is modulo u64, and goes to modulo u32",
    "$ modulo u256 h = hash(\"a\", sha256); }": "", "$ modulo u64 h = hash(\"a\", sha256); }": "this is modulo u256, and goes to modulo u64",
    "$ modulo u8[2] a = [1, 2]; str s = decode(a, utf8){\"?\"}; option<list<modulo u8>> b = encode(s, utf16le); }": "",
    "$ modulo u8[2] a = [1, 2]; str s = decode(a, utf8); }": "decode always has its fallback",
    "$ modulo u8[2] a = [1, 2]; str s = decode(a){\"?\"}; }": "decode takes bytes and their encoding",
    "$ modulo u8[2] a = [1, 2]; str s = decode(a, shiftJis){\"?\"}; }": "frc cannot compile this yet: gbk, gb18030, big5, eucJp, iso2022Jp, shiftJis and eucKr",
    "$ panic i64[2] a = [1, 2]; str s = decode(a, utf8){\"?\"}; }": "decode takes an array of modulo u8, and this is panic i64[2]",
    "$ list<modulo u8> a = [1]; str s = decode(a, utf8){\"?\"}; }": "frc cannot compile this yet: decode of a list",
    "ngc void g(read modulo u8[] a) { str s = decode(a, utf8){\"?\"}; }": "frc cannot compile this yet: decode of an array whose length is not known here",
    "$ modulo u8[2] a = [1, 2]; str s = decode(a, utf8){5}; }": "this is a number, and goes to str",
    "$ option<list<modulo u8>> b = encode(5, utf8); }": "encode takes a str, and this is a number",
    "$ match (encode(\"a\", utf8)) { some b => { } none => { } } }": "a list or a map given back is put in a variable",
    "$ list<modulo u8> e = []; list<modulo u8> b = encode(\"a\", latin1){e}; }": "frc cannot compile this yet: a fallback on encode",
    "$ modulo u64 h = hash(\"a\", xxh3); }": "frc cannot compile this yet: hash by xxh3 or blake3",
    "$ map<str, panic i64> m = { \"k\": 40 }; modulo u64 h = hash(m, fnv1a); }": "hash takes integers, bool, floats and str, and arrays, lists, structs and enums of them",
    "struct Q { ptr<Q> next; } ngc void g(read Q q) { modulo u64 h = hash(q, fnv1a); }": "hash takes integers, bool, floats and str",
}


class Tree:
    """The one reading of some tokens, as the text frc prints."""

    def __init__(self, rules, toks):
        self.p, self.toks, self.rests = grammar.Parser(rules, toks), toks, {}

    def parts(self, e, i, j):
        """What e is from token i to token j: a list of parts, each a token's text or a rule's name with its parts."""
        op, arg = e
        if op == "rule":
            inner = self.parts(self.p.rules[arg], i, j)
            return inner if len(inner) == 1 else [(arg, inner)]
        if op in ("lit", "class"):
            return [t[1] for t in self.toks[i:j]]
        if op == "opt":
            return [] if i == j else self.parts(arg, i, j)
        if op == "alt":
            return next(self.parts(part, i, j) for part in arg if j in self.p.ends(part, i))
        if op == "many":
            out = []
            while i < j:
                for k in sorted(self.p.ends(arg, i)):
                    if j in self.p.ends(e, k):
                        out += self.parts(arg, i, k)
                        i = k
                        break
            return out
        if not arg:
            return []
        rest = self.rests.setdefault(id(arg), ("seq", arg[1:]))
        self.p.kept.append(arg)
        k = next(k for k in self.p.ends(arg[0], i) if j in self.p.ends(rest, k))
        return self.parts(arg[0], i, k) + self.parts(rest, k, j)

    def text(self, start):
        out = []

        def show(part):
            if isinstance(part, str):
                out.append(part)
            else:
                out.append("(" + part[0])
                for p in part[1]:
                    show(p)
                out.append(")")
        show((start, self.parts(self.p.rules[start], 0, len(self.toks))))
        return "\n".join(out) + "\n"


class Maker:
    """Makes up programs from the rules."""
    WORDS = {"NAME": ["a", "b", "my-value", "by", "slow", "err", "index", "file", "many"], "TYPENAME": ["Box", "list", "Kind"], "INTTYPE": ["i8", "u64"], "FLOATTYPE": ["f64", "f8p"],
             "BIGTYPE": ["infi", "inff20"], "INT": ["0", "0x1F", "7_000"], "FLOAT": ["1.5"], "TBITS": ["0t10-01", "0t-"], "CHAR": ["'a'", "'\\n'"], "STRING": ['"s"', '"a\\"b"'], "CSTRING": ['c"s"'],
             "TEMPLATE": ["`${a}`"], "TRY": ["?"], "RAW": ["{ {} x }"]}

    def __init__(self, rules, rng):
        self.rules, self.rng = rules, rng
        self.cost = {n: 99 for n in rules}
        for _ in rules:
            for n, e in rules.items():
                self.cost[n] = min(self.cost[n], self.least(e) + 1)

    def least(self, e):
        """How deep e goes at the least."""
        op, arg = e
        if op == "rule":
            return self.cost[arg]
        if op == "seq":
            return max(map(self.least, arg), default=0)
        return min(map(self.least, arg)) if op == "alt" else 0

    def make(self, e, deep):
        op, arg = e
        self.left -= 1
        if self.left < 0:
            deep = 0
        if op == "lit":
            return [arg]
        if op == "class":
            return [self.rng.choice(self.WORDS[arg])]
        if op == "rule" and arg == "words":
            # Words that fit together, as check_grammar.py's words_ok has it.
            some = [["recursive"], ["recursive", "unbound"], ["hot"], ["nondet"], ["wait", "async"], ["throws", "(", "str", ",", "bool", ")"]]
            out = [[self.rng.choice(["gc", "ngc"])]] + ([self.rng.choice(some)] if self.rng.random() < 0.4 else [])
            self.rng.shuffle(out)
            return [t for word in out for t in word]
        if op == "rule":
            return self.make(self.rules[arg], deep - 1)
        if op == "seq":
            return [t for part in arg for t in self.make(part, deep)]
        if op == "alt":
            fit = [p for p in arg if self.least(p) <= deep]
            return self.make(self.rng.choice(fit) if fit else min(arg, key=self.least), deep)
        if self.least(arg) > deep:
            return []
        return [t for _ in range(self.rng.choice([0, 0, 1] if op == "opt" else [0, 1, 1, 2])) for t in self.make(arg, deep)]


def made_up(rules, count, rng):
    """Programs from the rules, and the same with a token left out, doubled, changed or moved."""
    maker = Maker(rules, rng)
    starts = list(grammar.STARTS.items())
    out = []
    while len(out) < count:
        kind, start = rng.choice(starts + starts[:1] * 3)
        maker.left = 1500
        toks = maker.make(rules[start], rng.randint(12, 34))
        # A ? that passes an error up is one only in front of some tokens, so any other is left out.
        toks = [t for t, after in zip(toks, toks[1:] + [";"]) if t != "?" or after in grammar.AFTER_TRY or start == "config" or ":" in toks]
        if not 3 < len(toks) < 250:
            continue
        if rng.random() < 0.4:
            i, j = rng.randrange(len(toks)), rng.randrange(len(toks))
            how = rng.randrange(4)
            if how == 0:
                del toks[i]
            elif how == 1:
                toks.insert(i, toks[i])
            elif how == 2:
                toks[i] = toks[j]
            else:
                toks[i], toks[j] = toks[j], toks[i]
        lines = [" ".join(toks[k:k + 12]) for k in range(0, len(toks), 12)]
        tail = "\nstruct Box { bool a ; }\nenum Kind { one }\n" if kind != "fahr-config" else "\n"
        out.append((f"made up, {len(out) + 1}", kind, "\n".join(lines) + tail))
    return out


def expected(rules, keywords, src, start):
    """How many readings there are, and the tree, or the line of the token that does not fit."""
    try:
        toks = grammar.lex(src, keywords)
    except grammar.Bad:
        return 0, None
    t = Tree(rules, toks)
    n = t.p.ends(("rule", start), 0).get(len(toks), 0)
    if n == 1:
        return 1, t.text(start)
    far = t.p.far
    return n, toks[far][2] if far < len(toks) else src.rstrip().count("\n") + 1


def check_pack(bad):
    """The launcher's `frc pack` (frc/pack.sh): the library's name and version come from fahr.config's `package` block,
    not the command line. It bundles the project's `publish` files, stores the blob content-addressed by its sha256, adds
    the version to index/<ab>/NAME, and signs the index when given a key. A version is immutable unless --force. When the
    project is a git work tree whose HEAD carries tags, the version must be one of them, or --force. The bundle it writes
    resolves back through the registry source, and a re-signed index stays verifiable (ssh-keygen -Y will not overwrite a
    .sig, so pack clears it first)."""
    frc = os.path.join(ROOT, "frc", "frc")
    geom_if = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n"
    geom_fa = "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s) { ret s.w; }\n"
    main_fa = "import geometry { area, Shape };\nngc panic i64 use(read Shape s) { ret area(s); }\n"

    def write(path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)

    def read(path):
        return open(path).read() if os.path.exists(path) else None

    def cfg(version, publish, name="geometry"):
        return f'package {{ name "{name}"; version "{version}"; }}\n{publish}\n'

    def pack(cwd, flags, reg, env_extra=None):
        env = dict(os.environ, FRC_COLOR="never")
        if env_extra:
            env.update(env_extra)
        r = subprocess.run([frc, "pack", *flags, "--registry", reg], cwd=cwd,
                           stdin=subprocess.DEVNULL, capture_output=True, env=env, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")

    def check(path, reg):
        env = dict(os.environ, FRC_REGISTRY=reg, FRC_COLOR="never")
        r = subprocess.run([frc, "check", path], capture_output=True, env=env, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace") + r.stderr.decode(errors="replace")

    def clean(out):
        return "".join(ln for ln in errors_in(out).splitlines(True) if "signature not checked" not in ln)

    def idx_lines(reg):
        return [ln for ln in (read(os.path.join(reg, "index", "ge", "geometry")) or "").splitlines() if ln.strip()]

    def empty_registry(name):
        reg = os.path.join(tmp, name)
        os.makedirs(os.path.join(reg, "index"))
        os.makedirs(os.path.join(reg, "blobs"))
        return reg

    tmp = tempfile.mkdtemp(prefix="frcpack")
    try:
        lib = os.path.join(tmp, "geomlib")
        write(os.path.join(lib, "geometry.ifahr"), geom_if)
        write(os.path.join(lib, "geometry.fahr"), geom_fa)
        write(os.path.join(lib, "fahr.config"), cfg("1.0.0", "publish sources;"))
        reg = empty_registry("registry")

        # Identity comes from the config; a name or version on the command line is refused.
        rc, out = pack(lib, ["geometry"], reg)
        if rc == 0 or "no name or version" not in out:
            bad.append(f"pack: a positional argument should be refused, and gives {rc} and {out!r}")

        # pack writes a content-addressed blob and one index line, the digest the blob's sha256.
        rc, out = pack(lib, [], reg)
        digest = None
        if rc != 0:
            bad.append(f"pack: packing geometry 1.0.0 should succeed, and gives {rc} and {out!r}")
        lines = idx_lines(reg)
        if len(lines) != 1 or not lines[0].startswith("1.0.0 sha256:"):
            bad.append(f"pack: the index should have one 1.0.0 line, and is {lines!r}")
        else:
            _, digest, rel = lines[0].split()
            blob = os.path.join(reg, rel)
            if not os.path.exists(blob):
                bad.append(f"pack: the blob {rel} should exist")
            elif f"sha256:{hashlib.sha256(open(blob, 'rb').read()).hexdigest()}" != digest:
                bad.append("pack: the index digest should be the blob's sha256")

        # Round-trip: a consumer resolves the packed library and pins the same digest.
        proj = os.path.join(tmp, "proj")
        write(os.path.join(proj, "main.fahr"), main_fa)
        write(os.path.join(proj, "fahr.config"), 'libs { geometry version "1.0.0"; }\n')
        rc, out = check(proj, reg)
        if rc != 0 or clean(out):
            bad.append(f"pack: the packed library should resolve clean, and gives {rc} and {out!r}")
        elif digest and digest not in (read(os.path.join(proj, "fahr.lock")) or ""):
            bad.append("pack: the lock should pin the packed digest")

        # Immutability: an identical re-pack is a no-op; a changed version needs --force, which replaces in place.
        rc, out = pack(lib, [], reg)
        if rc != 0 or "nothing to do" not in out or len(idx_lines(reg)) != 1:
            bad.append(f"pack: an identical re-pack should be a no-op, and gives {rc} and {out!r}")
        write(os.path.join(lib, "geometry.fahr"), geom_fa + "ngc panic i64 peri(read Shape s) { ret s.w + s.h; }\n")
        rc, out = pack(lib, [], reg)
        if rc == 0 or "--force" not in out:
            bad.append(f"pack: a changed version should need --force, and gives {rc} and {out!r}")
        rc, out = pack(lib, ["--force"], reg)
        if rc != 0 or len(idx_lines(reg)) != 1:
            bad.append(f"pack: --force should replace the version in place, and gives {rc} and lines {idx_lines(reg)!r}")

        # The explicit `publish file { }` form packs the same way.
        lib2 = os.path.join(tmp, "geomlib2")
        write(os.path.join(lib2, "geometry.ifahr"), geom_if)
        write(os.path.join(lib2, "geometry.fahr"), geom_fa)
        write(os.path.join(lib2, "fahr.config"), cfg("2.0.0", 'publish file { "geometry.ifahr"; "geometry.fahr"; }'))
        reg2 = empty_registry("registryB")
        rc, out = pack(lib2, [], reg2)
        if rc != 0 or len(idx_lines(reg2)) != 1:
            bad.append(f"pack: a publish file list should pack, and gives {rc} and {out!r}")

        # No package block is refused; a config without publish is refused; a list without the interface is refused.
        nopkg = os.path.join(tmp, "nopkg")
        write(os.path.join(nopkg, "geometry.ifahr"), geom_if)
        write(os.path.join(nopkg, "fahr.config"), "publish sources;\n")
        rc, out = pack(nopkg, [], empty_registry("registryP"))
        if rc == 0 or "no package block" not in out:
            bad.append(f"pack: no package block should be refused, and gives {rc} and {out!r}")
        nostmt = os.path.join(tmp, "nostmt")
        write(os.path.join(nostmt, "geometry.ifahr"), geom_if)
        write(os.path.join(nostmt, "geometry.fahr"), geom_fa)
        write(os.path.join(nostmt, "fahr.config"), cfg("1.0.0", "pedantic all;"))
        rc, out = pack(nostmt, [], empty_registry("registryC"))
        if rc == 0 or "no publish statement" not in out:
            bad.append(f"pack: no publish statement should be refused, and gives {rc} and {out!r}")
        noif = os.path.join(tmp, "noif")
        write(os.path.join(noif, "geometry.ifahr"), geom_if)
        write(os.path.join(noif, "geometry.fahr"), geom_fa)
        write(os.path.join(noif, "fahr.config"), cfg("1.0.0", 'publish file { "geometry.fahr"; }'))
        rc, out = pack(noif, [], empty_registry("registryD"))
        if rc == 0 or "geometry.ifahr" not in out:
            bad.append(f"pack: a list without the interface should be refused, and gives {rc} and {out!r}")

        # In a git work tree, the config version must match a tag on HEAD; --force packs past a mismatch.
        if shutil.which("git") is not None:
            glib = os.path.join(tmp, "gitlib")
            write(os.path.join(glib, "geometry.ifahr"), geom_if)
            write(os.path.join(glib, "geometry.fahr"), geom_fa)
            write(os.path.join(glib, "fahr.config"), cfg("1.0.0", "publish sources;"))
            genv = dict(os.environ, GIT_AUTHOR_NAME="x", GIT_AUTHOR_EMAIL="x@y.z",
                        GIT_COMMITTER_NAME="x", GIT_COMMITTER_EMAIL="x@y.z")

            def git(*a):
                subprocess.run(["git", "-C", glib, *a], env=genv, stdin=subprocess.DEVNULL,
                               capture_output=True, timeout=60)

            git("init", "-q")
            git("add", "-A")
            git("commit", "-qm", "init")
            git("tag", "v2.0.0")                      # HEAD is tagged 2.0.0, the config says 1.0.0
            greg = empty_registry("registryG")
            rc, out = pack(glib, [], greg)
            if rc == 0 or "not a git tag" not in out:
                bad.append(f"pack: a version off the HEAD tag should be refused, and gives {rc} and {out!r}")
            rc, out = pack(glib, ["--force"], greg)
            if rc != 0:
                bad.append(f"pack: --force should pack past a tag mismatch, and gives {rc} and {out!r}")
            git("tag", "v1.0.0")                      # HEAD now also carries the matching tag
            greg2 = empty_registry("registryG2")
            rc, out = pack(glib, [], greg2)
            if rc != 0 or len(idx_lines(greg2)) != 1:
                bad.append(f"pack: a version matching a HEAD tag should pack, and gives {rc} and {out!r}")

        # Signing: a packed, signed index verifies on resolve; a second signed pack re-signs (ssh-keygen -Y will not
        # overwrite a .sig, so a stale one would brick the registry); an unsigned change to a signed index is refused.
        if shutil.which("ssh-keygen") is not None:
            key = os.path.join(tmp, "signer")
            subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", "registry@fahr", "-f", key],
                           stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
            pub = open(key + ".pub").read().split()
            sreg = empty_registry("registryS")
            write(os.path.join(sreg, "allowed_signers"), f"registry@fahr {pub[0]} {pub[1]}\n")
            write(os.path.join(sreg, "root.txt"), "format 1\nprincipal registry@fahr\n")
            slib = os.path.join(tmp, "slib")
            write(os.path.join(slib, "geometry.ifahr"), geom_if)
            write(os.path.join(slib, "geometry.fahr"), geom_fa)
            write(os.path.join(slib, "fahr.config"), cfg("1.0.0", "publish sources;"))
            rc1, o1 = pack(slib, ["--key", key], sreg)
            write(os.path.join(slib, "fahr.config"), cfg("1.1.0", "publish sources;"))
            rc2, o2 = pack(slib, ["--key", key], sreg)
            if rc1 != 0 or rc2 != 0:
                bad.append(f"pack: signed packs should succeed, and give {rc1}/{o1!r} and {rc2}/{o2!r}")
            sproj = os.path.join(tmp, "sproj")
            write(os.path.join(sproj, "main.fahr"), main_fa)
            write(os.path.join(sproj, "fahr.config"), 'libs { geometry version "1.1.0"; }\n')
            rc, out = check(sproj, sreg)
            if rc != 0 or clean(out) or "may be tampered" in out or "signature not checked" in out:
                bad.append(f"pack: a signed, re-signed index should verify on resolve, and gives {rc} and {out!r}")
            write(os.path.join(slib, "fahr.config"), cfg("1.2.0", "publish sources;"))
            rc, out = pack(slib, [], sreg)
            if rc == 0 or "signed" not in out:
                bad.append(f"pack: an unsigned change to a signed index should be refused, and gives {rc} and {out!r}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    sys.setrecursionlimit(100000)
    args = sys.argv[1:]
    count = int(args[args.index("--random") + 1]) if "--random" in args else 200
    seed = int(args[args.index("--seed") + 1]) if "--seed" in args else 1
    build()
    import tables
    rules, keywords = tables.load()
    with open(os.path.join(ROOT, "docs", "grammar.md"), encoding="utf8") as f:
        page = f.read()
    cases = [(f"grammar.md, {kind} example {n}", kind, code)
             for n, (kind, code) in enumerate(re.findall(r"```((?:i?fahr|fahr-config)(?:-refused)?)\n(.*?)```", page, re.S), 1)]
    for path in sorted(glob.glob(os.path.join(ROOT, "examples", "*.fahr"))):
        with open(path, encoding="utf8") as f:
            cases.append((os.path.relpath(path, ROOT), "fahr", f.read()))
    cases += [(f"odd value {value!r}", "fahr", f"ngc void f() {{ x = {value}; }}\n") for value in ODD]
    cases += [(f"program {code!r}", "fahr", code + "\n") for code in WHOLE]
    fixed = len(cases)
    cases += made_up(rules, count, random.Random(seed))
    bad, refusals = [], 0
    for code, part in [*WRONG.items(), *PROOFS.items()]:
        status, out = run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        # One error, with the notes that say more about it, and maybe warnings
        told = [line for line in errors_in(out).splitlines() if ": note: " not in line]
        if status != int(part != "") or part not in out or part and (not errors_in(out).startswith("a.fahr:") or len(told) != 1):
            bad.append(f"{code!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for code, plain in REGIONS:
        status, out = run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        lines = out.splitlines()
        said = sorted(re.search(r"ngc (?:void|panic i64) (\w+)\(", code.replace("$", "ngc void f() {").splitlines()[int(line.split(":")[1]) - 1]).group(1)
                      for line in lines if PLAIN in line)
        if status != 0 or errors_in(out) or said != sorted(plain):
            bad.append(f"{code!r}: should say {plain} stay plain, and gives {status} and {out!r}")
    for code, part in CONTRACTS.items():
        status, out = run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        if status != int(part != "" and not part.startswith("warning: ")) or part not in out or not part and errors_in(out):
            bad.append(f"{code!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for config, name, part in OPTIONS:
        status, out = run(f"options {name}", "fahr.config", config + "\n")
        if out != part + "\n" if status == 0 else part not in out or not out.startswith("fahr.config:"):
            bad.append(f"fahr.config {config!r} for {name}: should give {part!r}, and gives {status} and {out!r}")
    for options, code, part in CASES:
        status, out = run(f"check {options}", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        if status != int(part != "") or part not in out:
            bad.append(f"{code!r} with {options!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for code, part in TOLD.items():
        status, out = run("read", "a.fahr", code + "\n")
        if status != 1 or part not in out or not out.startswith("a.fahr:") or out.count("\n") != 1:
            bad.append(f"{code!r}: should say {part!r}, and gives {status} and {out!r}")
    for name, main_src, sections, part in MODULES:
        status, out = run_modules(main_src, sections)
        if status != int(part != "") or part not in errors_in(out):
            bad.append(f"module test {name!r}: should {'say ' + repr(part) if part else 'check clean'}, and gives {status} and {out!r}")
    # The launcher itself, resolving real .ifahr files on disk: the example project has a library, its interface, and a
    # program that imports it, and must come out clean through `frc check FOLDER`.
    proj = os.path.join(ROOT, "examples", "modules")
    r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "check", proj], capture_output=True, timeout=300)
    proj_out = r.stdout.decode(errors="replace")
    if r.returncode != 0 or errors_in(proj_out):
        bad.append(f"the examples/modules project: should check clean, and gives {r.returncode} and {proj_out!r}")
    # The file library in the standard library home (frc/lib): it must match its own interface, every one of its host
    # calls must lower to the fs capability, and a program that imports it must resolve the interface from frc/lib and
    # check clean. The names paths and data carry are bytes; str paths and void returns wait on encode/decode and
    # result<void, E> (a later change).
    lib = os.path.join(ROOT, "frc", "lib", "file.fahr")
    r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "check", lib], capture_output=True, timeout=300)
    lib_out = r.stdout.decode(errors="replace")
    if r.returncode != 0 or errors_in(lib_out):
        bad.append(f"the file library: should match its interface, and gives {r.returncode} and {lib_out!r}")
    r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "asm", lib], capture_output=True, timeout=300)
    calls = r.stdout.decode(errors="replace").count("hostio 10")
    if r.returncode != 0 or calls != 7:
        bad.append(f"the file library: should lower 7 fs calls to hostio 10, and gives {r.returncode} and {calls}")
    proj = os.path.join(ROOT, "examples", "fileio")
    r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "check", proj], capture_output=True, timeout=300)
    proj_out = r.stdout.decode(errors="replace")
    if r.returncode != 0 or errors_in(proj_out):
        bad.append(f"the examples/fileio project: should check clean, and gives {r.returncode} and {proj_out!r}")
    # Text in quotes that starts an array is its bytes: a host is given those, not the str's length in the word before them.
    tmp = tempfile.mkdtemp(prefix="frctext")
    src = os.path.join(tmp, "a.fahr")
    with open(src, "w") as f:
        f.write("host panic i64 out(panic i64 arg, read modulo u8[] b, edit modulo u8[] o) = 1;\n"
                "ngc panic i64 main() {\n    modulo u8[5] q = \"x.txt\";\n    modulo u8[1] none = 0;\n"
                "    panic i64 n = out(0, q, none) else { ret 9; };\n    if (n == 5) { ret 0; }\n    ret 8;\n}\n")
    exe = os.path.join(tmp, "a")
    r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "build", src, "-o", exe], capture_output=True, timeout=300)
    if r.returncode != 0:
        bad.append(f"text into an array: should build, and gives {r.returncode} and {r.stderr.decode(errors='replace')!r}")
    else:
        r = subprocess.run([exe], capture_output=True, timeout=60)
        if r.returncode != 0 or r.stdout != b"x.txt":
            bad.append(f"text into an array: should write x.txt, and ends with {r.returncode} and writes {r.stdout!r}")
    check_stdlib(bad)
    check_packages(bad)
    check_registry(bad)
    check_keygen(bad)
    check_builds(bad)
    check_progress(bad)
    check_sigdiff(bad)
    check_trust_verify(bad)
    check_pack(bad)
    # `frc symbols FILE` reports the declarations and references frc's own resolver found, one JSON object a line. A
    # clean program gives every declaration (functions, parameters, locals) and every use that binds to one of them,
    # and a program with an error gives none and fails. The last symbol declared in a scope is the guard here: an
    # off-by-one once dropped it, while its uses still showed, so the loop runs to the highest index, not past it.
    sym_src = ("ngc panic i64 add(panic i64 x, panic i64 y) {\n"
               "    ret x + y;\n"
               "}\n"
               "ngc panic i64 main() {\n"
               "    panic i64 a = 5;\n"
               "    panic i64 b = add(a, 7) else { ret 0; };\n"
               "    ret b;\n"
               "}\n")
    with tempfile.TemporaryDirectory() as d:
        src = os.path.join(d, "syms.fahr")
        open(src, "w").write(sym_src)
        r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "symbols", src], capture_output=True, timeout=300)
        sym_out = r.stdout.decode(errors="replace")
        rows = [json.loads(line) for line in sym_out.splitlines() if line.startswith("{")]
        decls = {o["name"]: o for o in rows if o["what"] == "decl"}
        decl_syms = {o["sym"] for o in rows if o["what"] == "decl"}
        refs = [o for o in rows if o["what"] == "ref"]
        if r.returncode != 0:
            bad.append(f"frc symbols: a clean program should exit 0, and gives {r.returncode} and {sym_out!r}")
        for want, kind in [("add", "function"), ("main", "function"), ("x", "local"), ("a", "local"), ("b", "local")]:
            if want not in decls or decls[want]["kind"] != kind:
                bad.append(f"frc symbols: should declare {want!r} as {kind}, and gives {sym_out!r}")
        # b is the last local declared, at line 6: the off-by-one used to leave it out.
        if "b" in decls and decls["b"]["line"] != 6:
            bad.append(f"frc symbols: b should be declared on line 6, and gives {decls['b']!r}")
        if any(o["sym"] not in decl_syms for o in refs):
            bad.append(f"frc symbols: every reference should bind to a declared symbol, and gives {sym_out!r}")
        if "add" in decls and not any(o["sym"] == decls["add"]["sym"] for o in refs):
            bad.append(f"frc symbols: the call to add should be a reference to it, and gives {sym_out!r}")
    with tempfile.TemporaryDirectory() as d:
        src = os.path.join(d, "bad.fahr")
        open(src, "w").write("ngc panic i64 main() { ret nope; }\n")
        r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "symbols", src], capture_output=True, timeout=300)
        if r.returncode == 0 or b'{"what"' in r.stdout:
            bad.append(f"frc symbols: a program with an error should fail with no symbols, and gives {r.returncode} and {r.stdout!r}")
    for k, (name, kind, code) in enumerate(cases):
        marked = kind.endswith("-refused")
        kind = kind.removesuffix("-refused")
        status, out = run("tree", NAMES[kind], code)
        n, want = expected(rules, keywords, code, grammar.STARTS[kind])
        where = f"{name}, seed {seed}" if k >= fixed else name
        if n > 1:
            bad.append(f"{where}: the grammar has {n} readings of it:\n{code}")
        elif n == 0:
            refusals += 1
            if status != 1 or not out.startswith(f"{NAMES[kind]}:"):
                bad.append(f"{where}: should be refused, and gives {status} and {out[:200]!r}:\n{code}")
            elif marked and want is not None and int(out.split(":")[1]) != want:
                bad.append(f"{where}: the error is on line {out.split(':')[1]}, not {want}: {out}")
        elif status != 0 or marked:
            bad.append(f"{where}: refused: {out}{code}" if status else f"{where}: should be refused")
        elif out != want:
            a, b = out.split("\n"), want.split("\n")
            d = next((d for d in range(min(len(a), len(b))) if a[d] != b[d]), min(len(a), len(b)))
            bad.append(f"{where}: part {d} of the tree differs: frc has {a[d - 3:d + 3]}, and the grammar {b[d - 3:d + 3]}")
    if bad:
        sys.exit("\n".join(bad[:10] + [f"{len(bad)} of {len(cases)} are wrong"]))
    print(f"frc: {fixed} programs and examples and {count} made-up ones, each with the tree it should have, or refused, as {refusals} are. {len(WRONG)} checks of names and types, {len(PROOFS)} of proofs, {len(CONTRACTS)} of contracts and loops, {len(OPTIONS) + len(CASES)} of fahr.config and recursion, {len(MODULES)} of separate compilation with the example project linked on disk, builds of programs that import modules, run, and the symbols command on a program and a refused one")


if __name__ == "__main__":
    main()

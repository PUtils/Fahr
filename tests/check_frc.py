#!/usr/bin/env python3
"""Checks frc's reader. Builds frc with mfc, and compares the tree it makes of each example in docs/grammar.md, each program in examples/ and programs made up from
the rules with the tree check_grammar.py's parser finds. frc has to refuse each example marked as refused, at the same token.

usage: check_frc.py [--random N] [--seed S]    MFC is where mfc is, and otherwise it is looked for next to this repository
"""
import glob
import os
import random
import re
import subprocess
import sys

import check_grammar as grammar

ROOT = grammar.ROOT
sys.path.insert(0, os.path.join(ROOT, "frc"))
MFC = os.environ.get("MFC", os.path.join(ROOT, "..", "microFahr", "build", "mfc"))
FRC = os.path.join(ROOT, "build", "frc")
FILES = ["tables", "store", "text", "tokens", "parse", "main"]
NAMES = {"fahr": "a.fahr", "ifahr": "a.ifahr", "fahr-config": "fahr.config"}


def build():
    subprocess.run([sys.executable, os.path.join(ROOT, "frc", "tables.py"), "--check"], check=True)
    os.makedirs(os.path.dirname(FRC), exist_ok=True)
    subprocess.run([MFC] + [os.path.join(ROOT, "frc", f + ".mfahr") for f in FILES] + ["-o", FRC], check=True)


def run(command, name, src):
    r = subprocess.run([FRC], input=f"{command}\n{name}\n".encode() + src.encode(), capture_output=True, timeout=300)
    return r.returncode, r.stdout.decode(errors="replace")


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
TOLD = {"ngc void f() { i64 x = 3; }": "1:16: error: this does not say what happens to a number that does not fit", "void f() { }": "1:1: error: this function does not say where its memory is",
        "clamp i8 f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = a < b < c; }": "comparisons do not chain",
        "ngc void f() { if (a == b == c) { } }": "comparisons do not chain", "gc ngc void f() { }": "1:4: error: a function is gc or ngc, and not both",
        "hot ngc hot void f() { }": "1:9: error: this word is already", "ngc unbound void f() { }": "1:5: error: only a recursive function can be unbound",
        "recursive void f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = 3 +; }": "1:23: error: expected a value here, not ;",
        "ngc void f() {\n  if (a) b = 1;\n}": "2:10: error: expected { here, not b", "ngc void f() { x = 1 ": "expected ; here, not the end of the file", "ngc void f() { x = 'ab'; }": "not one character",
        "ngc void f() { x = \"ab; }": "no closing", "@A (1)\n@A (2)": "2:2: error: this label is already defined", "@A ()\n": "this label has no value",
        "@N (3 +)\nngc void f() {\n  x = N;\n}": "3:7: error: expected a value here, not )"}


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
             "BIGTYPE": ["infi", "inff20"], "INT": ["0", "0x1F", "7_000"], "FLOAT": ["1.5"], "CHAR": ["'a'", "'\\n'"], "STRING": ['"s"', '"a\\"b"'], "CSTRING": ['c"s"'],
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
    for code, part in TOLD.items():
        status, out = run("check", "a.fahr", code + "\n")
        if status != 1 or part not in out or not out.startswith("a.fahr:") or out.count("\n") != 1:
            bad.append(f"{code!r}: should say {part!r}, and gives {status} and {out!r}")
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
    print(f"frc: {fixed} programs and examples and {count} made-up ones, each with the tree it should have, or refused, as {refusals} are")


if __name__ == "__main__":
    main()

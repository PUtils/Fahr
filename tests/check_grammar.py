#!/usr/bin/env python3
"""Checks docs/grammar.md. Reads the rules from its ebnf blocks, and fails unless every rule is defined and used, every fahr example and every program in
examples/ has exactly one reading, and every fahr-refused example has none.

usage: check_grammar.py [FILE.fahr ...]
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = {"NAME", "TYPENAME", "INTTYPE", "INT", "FLOAT", "CHAR", "STRING"}
INTTYPES = {"i8", "i16", "i32", "i64", "u8", "u16", "u32", "u64"}
BUILT_IN = {"chan", "thread"}
TOKEN = re.compile(r"""(?P<space>\s+|//[^\n]*|/\*.*?\*/)
  |(?P<FLOAT>\d+\.\d+(?!\w))
  |(?P<INT>(?:0x[0-9a-fA-F](?:_?[0-9a-fA-F])*|0b[01](?:_?[01])*|\d(?:_?\d)*)(?!\w))
  |(?P<NAME>[A-Za-z_](?:\w|-(?=[A-Za-z_]))*)
  |(?P<CHAR>'(?:\\[nt0\\'"]|[^'\\\n])')
  |(?P<STRING>"(?:\\[nt0\\'"]|[^"\\\n])*")
  |(?P<op><==>|==>|<<\||\|>>|\.\.|\+\+|--|==|!=|<=|>=|<<|>>|&&|\|\||\#\#|[-+*/%^~!&|<>=?:;,.\#@(){}\[\]])""", re.S | re.X | re.A)


class Bad(Exception):
    pass


def read_rules(text):
    """The rules in the page's ebnf blocks: name -> expression, as nested tuples."""
    src = "\n".join(re.findall(r"```ebnf\n(.*?)```", text, re.S))
    toks = re.findall(r'"[^"]+"|[A-Za-z][\w-]*|[=;|()\[\]{}]', src)
    if re.sub(r"\s", "", src) != "".join(toks):
        raise Bad("a character in an ebnf block is not part of the notation")
    rules, i = {}, 0

    def alt():
        nonlocal i
        options = [seq()]
        while toks[i] == "|":
            i += 1
            options.append(seq())
        return options[0] if len(options) == 1 else ("alt", tuple(options))

    def seq():
        nonlocal i
        parts = []
        while toks[i] not in "|;)]}":
            t = toks[i]
            i += 1
            if t in "([{":
                inner = alt()
                i += 1
                parts.append({"(": inner, "[": ("opt", inner), "{": ("many", inner)}[t])
            elif t[0] == '"':
                parts.append(("lit", t[1:-1]))
            else:
                parts.append(("class" if t in CLASSES else "rule", t))
        return ("seq", tuple(parts))

    while i < len(toks):
        name = toks[i]
        if name in rules or toks[i + 1] != "=":
            raise Bad(f"rule {name} is defined twice, or has no =")
        i += 2
        rules[name] = alt()
        if toks[i] != ";":
            raise Bad(f"rule {name} does not end with ;")
        i += 1
    return rules


def leaves(e):
    if e[0] in ("lit", "class", "rule"):
        yield e
    elif e[0] in ("alt", "seq"):
        for part in e[1]:
            yield from leaves(part)
    else:
        yield from leaves(e[1])


def lex(src, keywords):
    """Tokens as (kind, text, line, joined). >> becomes two joined > tokens, so that it can close two lists of type arguments."""
    out, pos, labels = [], 0, {}
    while pos < len(src):
        m = TOKEN.match(src, pos)
        if m is None:
            raise Bad(f"line {src.count(chr(10), 0, pos) + 1}: no token starts with {src[pos]!r}")
        pos = m.end()
        kind, text = m.lastgroup, m.group()
        line = src.count("\n", 0, m.start()) + 1
        if kind == "space":
            continue
        if kind == "NAME" and text in labels:
            out.extend((k, t, line, j) for k, t, _, j in labels[text])
            continue
        if kind == "NAME" and text in INTTYPES:
            kind = "INTTYPE"
        elif kind == "NAME" and text in keywords:
            kind = "op"
        if text == ">>":
            out += [("op", ">", line, True), ("op", ">", line, False)]
            continue
        out.append((kind, text, line, False))
        # A label's definition, @NAME (value), ends at the parenthesis that closes it.
        at = next((k for k in range(len(out) - 1, -1, -1) if out[k][1] == "@"), None)
        if at is not None and text == ")" and len(out) > at + 2:
            depth = sum((t[1] == "(") - (t[1] == ")") for t in out[at + 2:])
            if depth == 0:
                body = out[at + 3:-1]
                code = body[0][0] == "op" and body[0][1] in keywords or body[0][1] == "{" or any(t[1] in "=;" for t in body)
                labels[out[at + 1][1]] = body if code else out[at + 2:]
                del out[at:]
    return mark_types(out)


def mark_types(toks):
    """Turns each NAME that is declared as a type into a TYPENAME: structs, protocols, and type parameters and their bounds."""
    types, depth = set(BUILT_IN), 0
    for i, (kind, text, _, _) in enumerate(toks):
        depth += (text == "{") - (text == "}")
        if kind != "NAME":
            continue
        if i and toks[i - 1][1] in ("struct", "protocol"):
            types.add(text)
        # Type parameters follow a name being declared, which at the top level is every name with a < after it but a type's use.
        if depth == 0 and i + 1 < len(toks) and toks[i + 1][1] == "<":
            j = i + 2
            while toks[j][0] == "NAME" and toks[j + 1][1] in (",", ":", "+", ">"):
                types.add(toks[j][1])
                j += 2
    return [("TYPENAME" if k == "NAME" and t in types else k, t, n, j) for k, t, n, j in toks]


class Parser:
    """Counts readings. ends(e, i) maps each place an expression can end, from i, to the number of ways it gets there."""

    def __init__(self, rules, toks):
        self.rules, self.toks, self.memo, self.far = rules, toks, {}, 0

    def ends(self, e, i):
        key = (e, i)
        if key not in self.memo:
            self.memo[key] = None
            self.memo[key] = self.work(e, i)
        if self.memo[key] is None:
            raise Bad(f"the rules are left-recursive at {e}")
        return self.memo[key]

    def work(self, e, i):
        op, arg = e
        if op == "rule":
            found = self.ends(self.rules[arg], i)
            return {j: n for j, n in found.items() if self.words_ok(i, j)} if arg == "words" else found
        if op in ("lit", "class"):
            n = self.width(op, arg, i)
            self.far = max(self.far, i + n)
            return {i + n: 1} if n else {}
        out = {}
        if op == "alt":
            for part in arg:
                for j, n in self.ends(part, i).items():
                    out[j] = out.get(j, 0) + n
            return out
        if op == "opt":
            out = dict(self.ends(arg, i))
            out[i] = out.get(i, 0) + 1
            return out
        if op == "seq":
            here = {i: 1}
            for part in arg:
                after = {}
                for j, n in here.items():
                    for k, m in self.ends(part, j).items():
                        after[k] = after.get(k, 0) + n * m
                here = after
            return here
        todo = {i: 1}
        while todo:
            j = min(todo)
            n = todo.pop(j)
            out[j] = n
            for k, m in self.ends(arg, j).items():
                if k == j:
                    raise Bad("a repeated part of a rule can be empty")
                todo[k] = todo.get(k, 0) + n * m
        return out

    def width(self, op, want, i):
        if i >= len(self.toks):
            return 0
        kind, text, _, joined = self.toks[i]
        if op == "class":
            return int(kind == want)
        if want == ">>":
            return 2 if joined else 0
        # A word the grammar gives a meaning only in one place, as send in a protocol, is a NAME elsewhere.
        return int(text == want and kind in ("op", "NAME"))

    def words_ok(self, i, j):
        words = [t[1] for t in self.toks[i:j]]
        return len(set(words)) == len(words) and ("gc" in words) != ("ngc" in words) and ("unbound" not in words or "recursive" in words)


def readings(rules, keywords, src):
    toks = lex(src, keywords)
    p = Parser(rules, toks)
    n = p.ends(("rule", "program"), 0).get(len(toks), 0)
    where = f"line {toks[p.far][2]}, at {toks[p.far][1]!r}" if p.far < len(toks) else "the end"
    return n, where


def main():
    sys.setrecursionlimit(100000)
    with open(os.path.join(ROOT, "docs", "grammar.md"), encoding="utf8") as f:
        page = f.read()
    bad = []
    rules = read_rules(page)
    used = {leaf[1] for e in rules.values() for leaf in leaves(e) if leaf[0] == "rule"}
    bad += [f"rule {r} is used and not defined" for r in sorted(used - set(rules))]
    bad += [f"rule {r} is defined and not used" for r in sorted(set(rules) - used - {"program"})]
    if bad:
        sys.exit("\n".join(bad))
    listed = set(re.search(r"\*\*Keywords:\*\* `(.*?)`", page, re.S)[1].split())
    words = {leaf[1] for e in rules.values() for leaf in leaves(e) if leaf[0] == "lit" and leaf[1][0].isalpha()}
    # These are words only inside a protocol, and names elsewhere.
    for word in sorted(listed ^ (words - {"send", "recv", "repeat"})):
        bad.append(f"keyword {word} is in the list or the rules, and not in both")
    cases = [(f"grammar.md, {kind} example {n}", kind, code)
             for n, (kind, code) in enumerate(re.findall(r"```(fahr(?:-refused)?)\n(.*?)```", page, re.S), 1)]
    for path in sys.argv[1:] or sorted(glob.glob(os.path.join(ROOT, "examples", "*.fahr"))):
        with open(path, encoding="utf8") as f:
            cases.append((os.path.relpath(path, ROOT), "fahr", f.read()))
    for name, kind, code in cases:
        try:
            n, where = readings(rules, listed, code)
        except Bad as e:
            n, where = 0, str(e)
        if kind == "fahr" and n == 0:
            bad.append(f"{name}: not in the grammar, {where}")
        elif kind == "fahr" and n > 1:
            bad.append(f"{name}: {n} readings")
        elif kind == "fahr-refused" and n:
            bad.append(f"{name}: should be refused")
    if bad:
        sys.exit("\n".join(bad))
    print(f"grammar: {len(rules)} rules, {len(cases)} programs and examples, each with the readings it should have")


if __name__ == "__main__":
    main()

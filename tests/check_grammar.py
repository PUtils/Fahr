#!/usr/bin/env python3
"""Checks docs/grammar.md. Reads the rules from its ebnf blocks, and fails unless every rule is defined and used, every fahr, ifahr and fahr-config example
and every program in examples/ has exactly one reading, and every example marked as refused has none.

usage: check_grammar.py [FILE.fahr ...]
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = {"NAME", "TYPENAME", "INTTYPE", "FLOATTYPE", "BIGTYPE", "INT", "FLOAT", "CHAR", "STRING", "CSTRING", "TEMPLATE", "TRY", "RAW", "TBITS"}
INTTYPES = {s + n for s in "iu" for n in ("4", "8", "16", "32", "64", "128", "256")}
FLOATTYPES = {"f8p", "f8r", "f16", "f32", "f64", "f128", "f256"}
BUILT_IN = {"chan", "thread", "list", "map", "option", "result", "future"}
TYPES_IN_PLACE = {"file", "request", "response"}
STARTS = {"fahr": "program", "ifahr": "interface", "fahr-config": "config"}
# A ? is TRY in front of these: what ends an expression, and operators that cannot start a value.
AFTER_TRY = set("; ) , ] . + / % == != < <= > >= << >> <<| |>> ^ || | iff <==> implies ==> or and as is in else skip with".split())
ESCAPE = r"""\\(?:[nt0\\'"]|u\{[0-9a-fA-F]+\})"""
TOKEN = re.compile(r"""(?P<space>\s+|//[^\n]*|/\*.*?\*/)
  |(?P<CSTRING>c"(?:ESC|[^"\\\n])*")
  |(?P<FLOAT>\d+\.\d+(?!\w))
  |(?P<TBITS>0t[01-](?:_?[01-])*(?![\w-]))
  |(?P<INT>(?:0x[0-9a-fA-F](?:_?[0-9a-fA-F])*|0b[01](?:_?[01])*|\d(?:_?\d)*)(?!\w))
  |(?P<NAME>[A-Za-z_](?:\w|-(?=[A-Za-z_]))*)
  |(?P<CHAR>'(?:ESC|[^'\\\n])')
  |(?P<STRING>"(?:ESC|[^"\\\n])*")
  |(?P<TEMPLATE>`(?:\\.|[^`\\])*`)
  |(?P<op><==>|==>|<<\||\|>>|\.\.\.|\.\.|\+\+|--|==|=>|!=|<=|>=|<<|>>|&&|\|\||\#\#|[-+*/%^~!&|<>=?:;,.\#@(){}\[\]])""".replace("ESC", ESCAPE), re.S | re.X | re.A)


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
    out, pos, labels, raw = [], 0, {}, False
    while pos < len(src):
        m = TOKEN.match(src, pos)
        if m is None:
            raise Bad(f"line {src.count(chr(10), 0, pos) + 1}: no token starts with {src[pos]!r}")
        if src.startswith("/*", pos) and m[0] == "/":
            raise Bad(f"line {src.count(chr(10), 0, pos) + 1}: this comment is never closed")
        pos = m.end()
        kind, text = m.lastgroup, m.group()
        line = src.count("\n", 0, m.start()) + 1
        if kind == "space":
            continue
        if kind == "NAME" and text in labels:
            out.extend((k, t, line, j) for k, t, _, j in labels[text])
            continue
        if raw and text == "{":
            # The text of a lang or parse block, to the brace that closes it.
            depth, end = 1, pos
            while depth:
                if end == len(src):
                    raise Bad(f"line {line}: this block is not closed")
                depth += (src[end] == "{") - (src[end] == "}")
                end += 1
            out.append(("RAW", src[pos - 1:end], line, False))
            pos, raw = end, False
            continue
        raw = raw or text in ("lang", "parse") and text in keywords
        if kind == "NAME" and text in INTTYPES:
            kind = "INTTYPE"
        elif kind == "NAME" and text in FLOATTYPES:
            kind = "FLOATTYPE"
        elif kind == "NAME" and re.fullmatch(r"infi|inff\d*", text):
            kind = "BIGTYPE"
        elif kind == "NAME" and text in keywords:
            kind = "op"
        if text == ">>":
            out += [("op", ">", line, True), ("op", ">", line, False)]
            continue
        out.append((kind, text, line, False))
        # A label's definition, @NAME (value), ends at the parenthesis that closes it.
        at = next((k for k in range(len(out) - 3, -1, -1) if out[k][1] == "@" and out[k + 2][1] == "("), None)
        if at is not None and text == ")" and len(out) > at + 2:
            depth = sum((t[1] == "(") - (t[1] == ")") for t in out[at + 2:])
            if depth == 0:
                body = out[at + 3:-1]
                code = body[0][0] == "op" and body[0][1] in keywords or body[0][1] == "{" or any(t[1] in "=;" for t in body)
                labels[out[at + 1][1]] = body if code else out[at + 2:]
                del out[at:]
    out = [("TRY", *t[1:]) if t[1] == "?" and i + 1 < len(out) and out[i + 1][1] in AFTER_TRY else t for i, t in enumerate(out)]
    return mark_types(out)


def mark_types(toks):
    """Turns each NAME that is declared as a type into a TYPENAME: structs, enums, traits, protocols, and type parameters and their bounds. What another module
    declares cannot be seen here, so one of its names is taken as a type if it starts with a capital and is not all capitals."""
    types, depth, place = set(BUILT_IN), 0, set()
    def foreign(name):
        return name[0].isupper() and any(c.islower() for c in name)
    for i, (kind, text, _, _) in enumerate(toks):
        before = toks[i - 1][1] if i else ""
        after = toks[i + 1] if i + 1 < len(toks) else ("", "")
        if kind == "NAME" and text in TYPES_IN_PLACE and (after[0] == "NAME" or before == "<") and before != "enable":
            place.add(i)
        if kind == "NAME" and before == "." and toks[i - 2][0] == "NAME" and foreign(text) and after[0] == "NAME":
            place.add(i)
        if text == "import":
            j = i
            while j < len(toks) and toks[j][1] != ";":
                if toks[j][0] == "NAME" and toks[j - 1][1] in ("{", ",") and foreign(toks[j][1]):
                    types.add(toks[j][1])
                j += 1
    for i, (kind, text, _, _) in enumerate(toks):
        depth += (text == "{") - (text == "}")
        if kind != "NAME":
            continue
        if i and toks[i - 1][1] in ("struct", "protocol", "enum", "trait"):
            types.add(text)
        # Type parameters follow a name being declared, which at the top level is every name with a < after it but a type's use.
        if depth == 0 and i + 1 < len(toks) and toks[i + 1][1] == "<" and text != "index" and text not in BUILT_IN:
            j = i + 2
            while j + 1 < len(toks) and toks[j][0] == "NAME" and toks[j + 1][1] in (",", ":", "+", ">"):
                types.add(toks[j][1])
                j += 2
    return [("TYPENAME" if k == "NAME" and (t in types or i in place) else k, t, n, j) for i, (k, t, n, j) in enumerate(toks)]


class Parser:
    """Counts readings. ends(e, i) maps each place an expression can end, from i, to the number of ways it gets there."""

    def __init__(self, rules, toks):
        self.rules, self.toks, self.memo, self.kept, self.far = rules, toks, {}, [], 0

    def ends(self, e, i):
        # A rule's parts are the same objects every time, so where they are is enough to tell them apart. kept stops a place from being used again.
        key = (id(e), i)
        if key not in self.memo:
            self.kept.append(e)
            self.memo[key] = None
            self.memo[key] = self.work(e, i)
        if self.memo[key] is None:
            raise Bad(f"the rules are left-recursive at {e}")
        return self.memo[key]

    def work(self, e, i):
        op, arg = e
        if op == "rule":
            found = self.ends(self.rules[arg], i)
            if arg == "words":
                return {j: n for j, n in found.items() if self.words_ok(i, j)}
            if arg == "fallback" and self.typed_brace(i + 1):
                # A type's name right after a fallback's { is the type of its value, and not a struct literal's.
                return self.ends(self.TYPED_FALLBACK, i)
            return found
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

    TYPED_FALLBACK = ("seq", [("lit", "{"), ("rule", "cast-type"), ("rule", "expr"), ("lit", "}")])

    def typed_brace(self, i):
        return i + 1 < len(self.toks) and self.toks[i][0] == "TYPENAME" and self.toks[i + 1][1] == "{"

    def words_ok(self, i, j):
        words, depth = [], 0
        for _, text, _, _ in self.toks[i:j]:
            depth += (text == "(") - (text == ")")
            if depth == 0 and text != ")":
                words.append(text)
        return len(set(words)) == len(words) and ("gc" in words) != ("ngc" in words) and ("unbound" not in words or "recursive" in words)


def readings(rules, keywords, src, start):
    toks = lex(src, keywords)
    p = Parser(rules, toks)
    n = p.ends(("rule", start), 0).get(len(toks), 0)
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
    bad += [f"rule {r} is defined and not used" for r in sorted(set(rules) - used - set(STARTS.values()))]
    if bad:
        sys.exit("\n".join(bad))
    listed = set(re.search(r"\*\*Keywords:\*\* `(.*?)`", page, re.S)[1].split())
    local = set(re.search(r"\*\*Words in one place\.\*\*.*?: `(.*?)`", page, re.S)[1].split())
    config, todo = set(), ["config"]
    while todo:
        name = todo.pop()
        if name not in config:
            config.add(name)
            todo += [leaf[1] for leaf in leaves(rules[name]) if leaf[0] == "rule"]
    words = {leaf[1] for name, e in rules.items() if name not in config for leaf in leaves(e) if leaf[0] == "lit" and leaf[1][0].isalpha()}
    for word in sorted(listed & local | (listed | local) ^ words):
        bad.append(f"word {word} has to be in the rules, and in one of the two lists")
    cases = [(f"grammar.md, {kind} example {n}", kind, code)
             for n, (kind, code) in enumerate(re.findall(r"```((?:i?fahr|fahr-config)(?:-refused)?)\n(.*?)```", page, re.S), 1)]
    for path in sys.argv[1:] or sorted(glob.glob(os.path.join(ROOT, "examples", "*.fahr"))):
        with open(path, encoding="utf8") as f:
            cases.append((os.path.relpath(path, ROOT), "fahr", f.read()))
    for name, kind, code in cases:
        try:
            n, where = readings(rules, listed, code, STARTS[kind.removesuffix("-refused")])
        except Bad as e:
            n, where = 0, str(e)
        refused = kind.endswith("-refused")
        if not refused and n == 0:
            bad.append(f"{name}: not in the grammar, {where}")
        elif not refused and n > 1:
            bad.append(f"{name}: {n} readings")
        elif refused and n:
            bad.append(f"{name}: should be refused")
    if bad:
        sys.exit("\n".join(bad))
    print(f"grammar: {len(rules)} rules, {len(cases)} programs and examples, each with the readings it should have")


if __name__ == "__main__":
    main()

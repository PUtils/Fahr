#!/usr/bin/env python3
"""Writes frc/tables.mfahr: the rules of docs/grammar.md as a program for frc's parsing machine, in parse.mfahr.

usage: tables.py [--check]    --check writes nothing, and fails if the file is not up to date.

A rule becomes instructions. Where the next token alone decides between two ways to go on, the machine goes one way and never back. Where it does not, it remembers
the other way and returns to it if the first one fails.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "tests"))
import check_grammar as grammar

CLASSES = ["END", "NAME", "TYPENAME", "INTTYPE", "FLOATTYPE", "BIGTYPE", "INT", "FLOAT", "CHAR", "STRING", "CSTRING", "TEMPLATE", "TRY", "RAW", "TBITS"]
# The instructions, in parse.mfahr's order.
TOK, SHIFT, CALL, RET, UNLESS, CHOICE, JUMP, CUT, FAIL, ACCEPT = range(10)
# Once one of these is read, there is no other way to read what came before it.
CUTS = {"statement", "item"}
# What an error says was expected, where no way through a rule fits the next token.
SAID = {"expr": "a value", "unary": "a value", "primary": "a value", "postfix": "a value", "type": "a type", "base-type": "a type", "named-type": "a type",
        "cast-type": "a type to cast to", "statement": "a statement", "item": "a function, a type or a global block", "block": "a block in braces",
        "arm": "a case's name or a type", "arm-head": "a case's name, a type or else", "return-word": "ret", "word": "gc, ngc or another word in front of a function",
        "option": "an option of fahr.config", "scope": "all, or file and a list", "mode": "an overflow mode", "declaration": "a declaration", "param": "a parameter"}

# Sets of tokens that frc asks about itself.
SETS = {"TRY_SET": grammar.AFTER_TRY, "COMPARE_SET": ["==", "!=", "<", "<=", ">", ">="],
        "BETWEEN_SET": ["and", "or", "&", "|", "implies", "iff", "==>", "<==>", "?", ":", ",", ";", "(", ")", "{", "}", "="],
        "MODE_SET": ["modulo", "clamp", "panic", "assertive", "wassertive"],
        "RESULT_SET": ["void", "bool", "tbool", "str", "modulo", "clamp", "panic", "assertive", "wassertive", "INTTYPE", "FLOATTYPE", "BIGTYPE", "TYPENAME"]}


def load():
    with open(os.path.join(os.path.dirname(HERE), "docs", "grammar.md"), encoding="utf8") as f:
        page = f.read()
    rules = grammar.read_rules(page)
    keywords = set(re.search(r"\*\*Keywords:\*\* `(.*?)`", page, re.S)[1].split())
    return rules, keywords


class Tables:
    def __init__(self):
        self.rules, self.keywords = load()
        lits = {leaf[1] for e in self.rules.values() for leaf in grammar.leaves(e) if leaf[0] == "lit"} | {"@"}
        self.kinds = CLASSES + sorted(lits)
        self.kind = {k: i for i, k in enumerate(self.kinds)}
        self.names = list(self.rules)
        self.empty, self.first, self.follow = {}, {}, {}
        self.solve()
        self.code, self.sets, self.start = [], [], {}
        for name in self.names:
            self.start[name] = len(self.code)
            self.rule = name
            self.emit(self.rules[name], self.follow[name])
            if name in CUTS:
                self.code.append([CUT, 0, 0])
            self.code.append([RET, 0, 0])
        self.starts = []
        for name in grammar.STARTS.values():
            self.starts.append(len(self.code))
            self.code += [[CALL, name, self.names.index(name)], [ACCEPT, 0, 0]]
        for ins in self.code:
            if ins[0] == CALL:
                ins[1] = self.start[ins[1]]

    def nullable(self, e):
        op, arg = e
        if op == "rule":
            return self.empty[arg]
        if op == "seq":
            return all(map(self.nullable, arg))
        if op == "alt":
            return any(map(self.nullable, arg))
        return op in ("opt", "many")

    def firsts(self, e):
        op, arg = e
        if op == "rule":
            return self.first[arg]
        if op in ("lit", "class"):
            return frozenset([">" if arg == ">>" else arg])
        if op in ("opt", "many"):
            return self.firsts(arg)
        out = frozenset()
        for part in arg:
            out |= self.firsts(part)
            if op == "seq" and not self.nullable(part):
                break
        return out

    def spread(self, e, after):
        """Adds what can come after each rule used in e, when after can come after e."""
        op, arg = e
        if op == "rule":
            self.follow[arg] |= after
        elif op == "seq":
            for k, part in enumerate(arg):
                rest = ("seq", arg[k + 1:])
                self.spread(part, self.firsts(rest) | (after if self.nullable(rest) else frozenset()))
        elif op == "alt":
            for part in arg:
                self.spread(part, after)
        elif op == "opt":
            self.spread(arg, after)
        elif op == "many":
            self.spread(arg, after | self.firsts(arg))

    def solve(self):
        self.empty = {n: False for n in self.names}
        self.first = {n: frozenset() for n in self.names}
        self.follow = {n: frozenset(["END"] if n in grammar.STARTS.values() else []) for n in self.names}
        for step in (lambda: {n: (self.nullable(self.rules[n]), self.firsts(self.rules[n])) for n in self.names},):
            old = None
            while old != (old := step()):
                for n, (empty, first) in old.items():
                    self.empty[n], self.first[n] = empty, first
        old = None
        while old != (old := dict(self.follow)):
            for n in self.names:
                self.spread(self.rules[n], self.follow[n])

    def use(self, tokens):
        tokens = sorted(self.kind[t] for t in tokens)
        if tokens not in self.sets:
            self.sets.append(tokens)
        return self.sets.index(tokens)

    def both(self, a, b):
        """Whether one token can be in both sets. A word that is no keyword is also a NAME."""
        def wide(s):
            return s | ({"NAME"} if any(t[0].isalpha() and t not in self.keywords and t not in CLASSES for t in s) else set())
        return bool(a & b or "NAME" in a and "NAME" in wide(b) or "NAME" in b and "NAME" in wide(a))

    def unless(self, tokens):
        self.code.append([UNLESS, self.use(tokens), None])
        return len(self.code) - 1

    def emit(self, e, after):
        """Instructions for e, where after is what can come next."""
        op, arg = e
        if op == "lit" and arg == ">>":
            self.code.append([SHIFT, self.kind[">"], 0])
        elif op in ("lit", "class"):
            self.code.append([TOK, self.kind[arg], 0])
        elif op == "rule":
            self.code.append([CALL, arg, self.names.index(arg)])
        elif op == "seq":
            for k, part in enumerate(arg):
                rest = ("seq", arg[k + 1:])
                self.emit(part, self.firsts(rest) | (after if self.nullable(rest) else frozenset()))
        elif op == "opt":
            test = self.unless(self.firsts(arg))
            keep = self.both(self.firsts(arg), after)
            if keep:
                self.code.append([CHOICE, None, 0])
            at = len(self.code) - 1
            self.emit(arg, after)
            self.code[test][2] = len(self.code)
            if keep:
                self.code[at][1] = len(self.code)
        elif op == "many":
            top = self.unless(self.firsts(arg))
            keep = self.both(self.firsts(arg), after)
            if arg[0] == "rule" and arg[1] in CUTS or arg[0] == "seq" and len(arg[1]) == 1 and arg[1][0][1] in CUTS:
                assert not keep, (self.rule, keep)
            if keep:
                self.code.append([CHOICE, None, 0])
            at = len(self.code) - 1
            self.emit(arg, after | self.firsts(arg))
            self.code.append([JUMP, top, 0])
            self.code[top][2] = len(self.code)
            if keep:
                self.code[at][1] = len(self.code)
        else:
            ends, parts = [], list(arg)
            for k, part in enumerate(parts):
                def seen(p):
                    return self.firsts(p) | (after if self.nullable(p) else frozenset())
                test = self.unless(seen(part))
                later = frozenset().union(*map(seen, parts[k + 1:])) if k + 1 < len(parts) else frozenset()
                keep = self.both(seen(part), later)
                if keep:
                    self.code.append([CHOICE, None, 0])
                at = len(self.code) - 1
                self.emit(part, after)
                self.code.append([JUMP, None, 0])
                ends.append(len(self.code) - 1)
                self.code[test][2] = len(self.code)
                if keep:
                    self.code[at][1] = len(self.code)
            self.code.append([FAIL, self.names.index(self.rule), 0])
            for j in ends:
                self.code[j][1] = len(self.code)


def digits(n, width):
    """A number in base 64, in characters a microFahr string takes as they are."""
    out = ""
    for _ in range(width):
        n, d = divmod(n, 64)
        out = chr(35 + d + (d >= 57)) + out
    assert n == 0, "a number is too large for its place"
    return out


def write(t):
    had = len(t.sets)
    code = "".join(digits(op, 1) + digits(a, 2) + digits(b, 2) for op, a, b in t.code)
    sets = "".join("".join(digits(k, 2) for k in s) + "~" for s in t.sets)
    words = t.kinds[len(CLASSES):]
    said = "".join(SAID.get(n, n.replace("-", " ")) + "~" for n in t.names)
    out = ["// Written by tables.py from docs/grammar.md. Not to be changed by hand.", ""]
    out += [f"@KINDS ({len(t.kinds)})", f"@SETS ({len(t.sets)})", f"@CODE ({len(t.code)})", f"@RULES ({len(t.names)})", ""]
    out += [f"@K_{c} ({i})" for i, c in enumerate(CLASSES)]
    out += [f"@K_{k.upper()} ({t.kind[k]})" for k in sorted(t.keywords & set(t.kinds)) if k not in ("Undefined", "try")]
    out += [f"@K_{n} ({t.kind[k]})" for n, k in [("AT", "@"), ("LBRACE", "{"), ("RBRACE", "}"), ("LPAREN", "("), ("RPAREN", ")"), ("LESS", "<"), ("MORE", ">"), ("SHIFT", ">>"),
            ("COMMA", ","), ("COLON", ":"), ("PLUS", "+"), ("MINUS", "-"), ("STAR", "*"), ("SLASH", "/"), ("PERCENT", "%"), ("DOT", "."), ("DOTDOT", ".."), ("SEMI", ";"), ("EQUALS", "="), ("QUESTION", "?"),
            ("SAME", "=="), ("DIFFERENT", "!="), ("AT_MOST", "<="), ("AT_LEAST", ">="), ("BANG", "!"), ("TILDE", "~"), ("SHL", "<<"), ("ROTL", "<<|"), ("ROTR", "|>>"), ("AMP", "&"), ("BITAND", "&&"), ("BITOR", "||"), ("CARET", "^"), ("HASH", "#"), ("HASHES", "##"), ("LBRACKET", "["), ("RBRACKET", "]"), ("UP", "++"), ("DOWN", "--"),
            ("UNDEFINED", "Undefined")]]
    out += [f"@START_{n.upper()} ({p})" for n, p in zip(grammar.STARTS.values(), t.starts)]
    out += [f"@R_{n.upper().replace('-', '_')} ({i})" for i, n in enumerate(t.names)]
    out += [f"@{name} ({t.use(tokens)})" for name, tokens in SETS.items()]
    assert len(t.sets) == had
    out += ["", "void load_tables() {"]
    out += [f'    load_code("{code}");', f'    load_sets("{sets}");', f'    load_words("{" ".join(words)} ");']
    out += [f'    load_keys("{" ".join(sorted(t.keywords))} ");', f'    load_class("{" ".join(sorted(grammar.INTTYPES))} ", K_INTTYPE);',
            f'    load_class("{" ".join(sorted(grammar.FLOATTYPES))} ", K_FLOATTYPE);', f'    load_types("{" ".join(sorted(grammar.BUILT_IN))} ", 3);',
            f'    load_types("{" ".join(sorted(grammar.TYPES_IN_PLACE))} ", 2);', f'    load_rules("{" ".join(t.names)} ", "{said}");', "}", ""]
    return "\n".join(out)


def main():
    t = Tables()
    for tokens in SETS.values():
        t.use(tokens)
    text, path = write(t), os.path.join(HERE, "tables.mfahr")
    if "--check" in sys.argv:
        with open(path, encoding="utf8") as f:
            if f.read() != text:
                sys.exit("frc/tables.mfahr is not up to date with docs/grammar.md: run python3 frc/tables.py")
        return
    with open(path, "w", encoding="utf8") as f:
        f.write(text)
    choices = sum(op == CHOICE for op, _, _ in t.code)
    print(f"tables: {len(t.code)} instructions, {choices} of them choices to come back to, {len(t.sets)} sets, {len(t.kinds)} kinds of token")


if __name__ == "__main__":
    main()

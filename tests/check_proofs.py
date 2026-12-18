#!/usr/bin/env python3
"""Tests that what frc takes never goes wrong. Makes up programs full of indexes, ranges, loops and calls that change globals. Where frc refuses a statement, that statement
is taken out and the rest tried again, so most end as programs frc takes. Each of those is then run by the definition, as tests/run_hol.py has it, with values at the ends of
their types, and must never be rejected: an index outside its array, a range not kept, an Undefined that is used, a division by 0.

usage: check_proofs.py [--count N] [--seed S] [--jobs N]
"""
import os
import random
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import check_frc
import run_hol

INTS = ["panic i64", "panic i64", "panic i32", "panic i8", "panic u8", "panic u64", "modulo u8", "modulo i8", "clamp i64", "clamp i8", "modulo i64", "wassertive i8", "assertive i8", "panic i4", "modulo u4", "clamp i4"]


class Maker:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.names = 0
        self.funcs = []

    def pick(self, xs):
        return self.rng.choice(xs)

    def chance(self, p):
        return self.rng.random() < p

    def fresh(self, letter):
        self.names += 1
        # With the _, none is a type, as f16 would be.
        return f"{letter}_{self.names}"

    def int_type(self):
        if self.chance(0.45):
            a = self.pick([0, 0, 0, 1, -3, -128])
            b = a + self.pick([1, 4, 5, 10, 100])
            mode = self.pick(["", "", "", "clamp ", "modulo "])
            return f"{mode}{self.pick(['i64', 'i64', 'i8'])} in {a}..{b}"
        return self.pick(INTS)

    @staticmethod
    def width(t):
        return re.search(r"[iu]\d+", t)[0]

    def literal(self, w):
        if w in ("i4", "u4"):
            return self.pick(["0", "1", "2", "3", "5", "7"] + (["-1", "-5"] if w == "i4" else ["15"]))
        small = ["0", "1", "2", "3", "4", "5", "7", "10"]
        return self.pick(small + (["100", "127"] if w in ("i8", "u8") else ["100", "127", "128", "255", "1000"]) + (["-1", "-5", "-127"] if w[0] == "i" else []))

    def variables(self, env, w=None, array=False, plain=False):
        return [(n, t) for n, t, _ in env if ("[" in t) == array and t != "bool" and (w is None or self.width(t) == w)]

    def index(self, env, name, t):
        size = re.search(r"\[(\d*)\]$", t)[1]
        e = self.value(env, self.pick(["i64", "i64", "i8", "u8"]), 1)
        if self.chance(0.3) and size:
            e = str(self.rng.randrange(int(size)))
        return f"{name}[{e}]"

    def value(self, env, w, deep):
        """An expression of width w."""
        r = self.rng.random()
        here = self.variables(env, w)
        if deep <= 0 or r < 0.35:
            if here and self.chance(0.8):
                return self.pick(here)[0]
            return self.literal(w)
        if r < 0.65:
            op = self.pick(["+", "-", "+", "-", "*", "/", "%"])
            b = self.value(env, w, deep - 1)
            return f"({self.value(env, w, deep - 1)} {op} {b})"
        if r < 0.75:
            arrays = [(n, t) for n, t in self.variables(env, w, array=True)]
            if arrays:
                return self.index(env, *self.pick(arrays))
        if r < 0.85:
            other = self.pick(["i64", "i8", "i32", "u8", "u64"])
            return f"({self.value(env, other, deep - 1)} as {self.pick(['', 'modulo ', 'clamp ', 'panic '])}{w})"
        if r < 0.93:
            fs = [f for f in self.funcs if f[1] != "bool" and f[1] != "void" and self.width(f[1]) == w]
            if fs:
                call = self.call(env, self.pick(fs))
                if call:
                    return call
        if r < 0.97:
            return f"({self.condition(env, 1)} ? {self.value(env, w, deep - 1)} : {self.value(env, w, deep - 1)})"
        lens = [n for n, t in self.variables(env, array=True)]
        return f"{self.pick(lens)}.len" if w == "i64" and lens else self.literal(w)

    def call(self, env, f):
        args = []
        for how, t in f[2]:
            if how == "":
                args.append(self.value(env, self.width(t), 1))
                continue
            if "[" in t:
                fit = [n for n, u, _ in env if "[" in u and (u == t or re.sub(r"\[\d*\]", "[]", u) == t)]
            else:
                fit = [n for n, u, _ in env if u == t]
            if not fit:
                return None
            args.append(self.pick(fit))
        return f"{f[0]}({', '.join(args)})"

    def condition(self, env, deep):
        r = self.rng.random()
        if deep > 0 and r < 0.3:
            return f"({self.condition(env, deep - 1)} {self.pick(['and', 'or', 'and'])} {self.condition(env, deep - 1)})"
        if deep > 0 and r < 0.36:
            return f"not ({self.condition(env, deep - 1)})"
        if r < 0.42:
            fs = [f for f in self.funcs if f[1] == "bool"]
            if fs:
                call = self.call(env, self.pick(fs))
                if call:
                    return call
        here = self.variables(env)
        if not here:
            return self.pick(["true", "false"])
        n, t = self.pick(here)
        w = self.width(t)
        if r < 0.55 and t.startswith("panic i") and " in " not in t:
            return f"{n} is Undefined"
        if r < 0.72:
            a = self.pick([0, 0, 0, 1, -2])
            arrays = self.variables(env, array=True)
            if arrays and self.chance(0.4) and w == "i64":
                return f"{n} in 0..{self.pick(arrays)[0]}.len"
            return f"{n} in {a if w[0] == 'i' else 0}..{self.pick([4, 5, 10])}"
        return f"{n} {self.pick(['<', '<=', '>', '>=', '==', '!='])} {self.value(env, w, 1 if self.chance(0.4) else 0)}"

    def guard(self, env):
        """A test and what is done when it fails, so that more is proved after it."""
        here = self.variables(env)
        if not here:
            return []
        n, t = self.pick(here)
        if t.startswith("panic i") and " in " not in t and self.chance(0.5):
            return [f"if ({n} is Undefined) {{ {self.leave} }}"]
        return [f"if ({self.condition(env, 1)}) {{ {self.leave} }}"]

    @staticmethod
    def highest(t):
        ends = re.search(r"in (-?\d+)\.\.(-?\d+)", t)
        return str(int(ends[2]) - 1) if ends else {"i4": "7", "u4": "15", "i8": "127", "i32": "2147483647", "i64": "9223372036854775807", "u8": "255", "u64": "18446744073709551615"}[Maker.width(t)]

    def spoil(self, env, n, t, deep=1):
        """Something that may change n after it was tested, or may not."""
        ways = [f"{n} = {self.highest(t)};", f"{n}++;", "", ""]
        if n in self.spoilers:
            ways += [f"{self.spoilers[n]}();"] * 4 + [f"bool {self.fresh('b')} = {self.spoilers[n]}();"] * 2
        if t not in self.editors:
            self.editors[t] = self.fresh("e")
        ways += [f"{self.editors[t]}({n});"] * 4
        way = self.pick(ways)
        if deep and way and self.chance(0.4):
            i = self.fresh("i")
            return [self.pick([f"if ({self.condition(env, 0)}) {{", f"for (panic i64 {i} = 0; {i} < 2; {i}++) {{"]), [way], "}"]
        return way

    def recipe(self, env):
        """A test on a variable, something that may spoil it, and then a use that relies on the test."""
        arrays = [(n, t) for n, t, w in env if w and "[" in t and not t.endswith("[]")]
        here = [(n, t) for n, t, w in env if w and "[" not in t and t != "bool"]
        if not arrays or not here:
            return []
        a, u = self.pick(arrays)
        size = re.search(r"\[(\d+)\]$", u)[1]
        globals_here = [x for x in here if x[0] in self.spoilers]
        n, t = self.pick(globals_here if globals_here and self.chance(0.6) else here)
        out = [f"if ({n} is Undefined) {{ {self.leave} }}"] if t.startswith("panic i") and " in " not in t else []
        # Now and then one too far, which frc has to see.
        end = int(size) + self.pick([0, 0, 0, 1])
        test = self.pick([f"{n} in 0..{end}", f"{n} >= 0 and {n} < {end}", f"0 <= {n} and {n} <= {end - 1}", f"not ({n} < 0 or {n} >= {end})", f"{n} > {self.pick([-1, -1, -2])} and {n} <= {end - 1}"])
        use = self.pick([f"{a}[{n}] = 1;", f"{a}[{n}] = 1;", f"{self.width(u) and re.sub(r' in .*', '', u.split('[')[0]) if ' in ' not in u else 'panic i64'} {self.fresh('x')} = {a}[{n}];"])
        bad = self.spoil(env, n, t)
        bad = [bad] if bad else []
        call = self.spoilers.get(n)
        way = self.rng.randrange(13)
        if way == 0:
            return out + [[f"if ({test}) {{", bad + [use], "}"]]
        if way == 1:
            return out + [f"if (not ({test})) {{ {self.leave} }}"] + bad + [use]
        if way == 2 and call:
            return out + [[f"if ({self.pick([f'({test}) and {call}()', f'{call}() and ({test})', f'({test}) and ({call}() or true)', f'({test}) and not {call}()'])}) {{", [use], "}"]]
        if way == 3:
            return out + [[f"if (not ({test})) {{", [self.leave], "} else {", bad + [use], "}"], use]
        if way == 4:
            return out + [[f"if ({test}) {{", bad, "} else {", [self.leave], "}"], use]
        if way == 5:
            i = self.fresh("i")
            return out + [[f"if ({test}) {{", [[f"for (panic i64 {i} = 0; {i} < 3; {i}++) {{", [use] + bad, "}"]], "}"]]
        if way == 6:
            i = self.fresh("i")
            return out + [[f"for (panic i64 {i} = {self.pick([0, 0, -1])}; {i} {self.pick([f'< {end}', f'<= {end - 1}'])}; {i}++) {{", self.pick([[f"{a}[{i}] = 1;", f"{i}++;"], [f"{i} = {i} + 1;", f"{a}[{i}] = 1;"], [f"{a}[{i}] = 1;"],
                        [f"if ({self.condition(env, 0)}) {{ continue; }}", f"{a}[{i}] = 1;"]]), "}"]]
        if way == 7:
            x = self.fresh("x")
            first = [f"if ({self.condition(env, 0)}) {{", [f"{x} = 1;"], "}"]
            if self.chance(0.6):
                first[2:] = ["} else {", [self.pick([f"{x} = 2;", self.leave, f"{a}[0] = 1;"])], "}"]
            return out + [f"i64 in 0..5 {x};", first, f"{n} = {x} as {re.sub(r' in .*', '', t)};" if self.width(t) == "i64" and " in " not in t else f"if ({x} == 3) {{ {self.leave} }}"]
        if way == 8:
            k = self.fresh("k")
            return out + [f"i64 in 0..10 {k} = 0;", [f"if ({test}) {{", [[f"while ({k} < 3) {{", [use] + bad + [f"{k}++;"], "}"]], "}"]]
        if way == 9:
            return out + [self.pick([f"{a}[{n} % {size}] = 1;", f"{a}[({n} % {size} + {size}) % {size}] = 1;", f"{a}[{n} / 100 % {size}] = 1;"])]
        if way == 10:
            z, m, w = self.fresh("z"), self.fresh("m"), self.pick(["modulo", "wassertive", "clamp"])
            return [f"panic u8[10] {z} = 0;", f"{w} u8 {m} = 250;", f"{m} = {m} + {self.rng.randint(1, 12)};", f"{z}[({m} as panic i64) - {self.pick([250, 250, 251])}] = 1;"]
        if way == 11:
            z, i, k = self.fresh("z"), self.fresh("i"), self.fresh("k")
            return [f"panic u8[4] {z} = 0;", f"i64 in 0..10 {k} = 0;", [f"for (panic i64 {i} = 3; {i} < 6; {i}++) {{",
                    [f"{z}[{i} - {self.pick([3, 3, 2])}] = 1;", [f"if ({k} < 2) {{", [f"{i} = {self.pick([0, 1, 3])};", f"{k}++;"], "}"]], "}"]]
        return out + [f"if (not ({test})) {{ {self.leave} }}", [f"if ({self.condition(env, 1)}) {{", bad, "}"], use]

    def block(self, env, count, deep, loop):
        """Statements, as a list of lines and of lists, whose first line opens them."""
        env = list(env)
        out = []
        for _ in range(count):
            if self.chance(0.3):
                out += self.recipe(env)
                continue
            r = self.rng.random()
            if r < 0.22:
                t = self.int_type()
                n = self.fresh("x")
                if self.chance(0.12):
                    out.append(f"{t} {n};")
                else:
                    handler = self.pick([""] * 4 + [f" else {{ {self.leave} }}"]) if t.startswith("panic i") else ""
                    out.append(f"{t} {n} = {self.value(env, self.width(t), 2)}{handler};")
                env.append((n, t, True))
            elif r < 0.30:
                t = f"{self.pick(['panic u8', 'panic i64', 'i64 in 0..5', 'clamp i8'])}[{self.pick([1, 4, 5])}]"
                n = self.fresh("a")
                out.append(f"{t} {n} = 0;")
                env.append((n, t, True))
            elif r < 0.42:
                here = [(n, t) for n, t, w in env if w and "[" not in t and t != "bool"]
                if here:
                    n, t = self.pick(here)
                    out.append(self.pick([f"{n} = {self.value(env, self.width(t), 2)};", f"{n}{self.pick(['++', '--'])};"]))
            elif r < 0.56:
                here = [(n, t) for n, t, w in env if w and "[" in t]
                if here:
                    n, t = self.pick(here)
                    out.append(f"{self.index(env, n, t)} = {self.value(env, self.width(t), 2)};")
            elif r < 0.64:
                out += self.guard(env)
            elif r < 0.80 and deep > 0:
                cond = self.condition(env, 2)
                out.append([f"if ({cond}) {{", self.block(env, self.rng.randint(1, 3), deep - 1, loop), "} else {" if self.chance(0.4) else "}"])
                if out[-1][2] != "}":
                    out[-1] += [self.block(env, self.rng.randint(1, 2), deep - 1, loop), "}"]
            elif r < 0.92 and deep > 0:
                n = self.fresh("i")
                t = self.pick(["panic i64", "panic i64", "panic i32", "panic u8", "i64 in 0..10", "modulo u8"])
                end = self.pick([str(self.rng.randint(1, 9))] * 3 + [m + ".len" for m, u in self.variables(env, array=True)] + [m for m, u in self.variables(env, self.width(t))])
                if self.chance(0.75):
                    head = f"for ({t} {n} = {self.pick(['0', '0', '1'])}; {n} {self.pick(['<', '<', '<='])} {end}; {self.pick([n + '++', n + ' = ' + n + ' + 1'])})"
                else:
                    head = f"for ({t} {n} = {self.pick(['9', '4', '3'])}; {n} {self.pick(['>', '>='])} {self.pick(['0', '1', end])}; {n}--)"
                if self.chance(0.5):
                    head += " " + " ".join(self.claims("invariant", env, self.rng.randint(1, 3)))
                inner = self.block(env + [(n, t, self.chance(0.1))], self.rng.randint(1, 3), deep - 1, True)
                out.append([head + " {", inner, "}"])
            elif r < 0.95 and loop:
                out.append(f"if ({self.condition(env, 1)}) {{ {self.pick(['break', 'continue'])}; }}")
            else:
                if self.funcs:
                    call = self.call(env, self.pick(self.funcs))
                    if call:
                        out.append(call + ";")
        return out

    def bounded(self, body):
        """Puts unbound in front of most loops, as frc refuses one that it does not see end."""
        out = []
        for x in body:
            if isinstance(x, list):
                x = [self.bounded(y) if isinstance(y, list) else y for y in x]
                if isinstance(x[0], str) and re.match(r"(for|while) \(", x[0]) and self.chance(0.7):
                    x[0] = "unbound " + x[0]
            out.append(x)
        return out

    def claims(self, word, env, count):
        """Clauses about the variables in env, many of which do not hold. frc has to find out which do."""
        out = []
        for _ in range(count):
            here = [(n, t) for n, t, _ in env if "[" not in t and t != "bool"]
            if here:
                n, t = self.pick(here)
                low = "0" if self.width(t)[0] == "u" else self.pick(["0", "-1", "-5"])
                out.append(f"{word} " + self.pick([f"{n} >= {low}", f"{n} < 127", f"{n} in 0..{self.pick([4, 5, 10, 100])}", f"({n} < {self.pick([4, 5, 10])} or {n} > {self.pick([3, 5, 100])})",
                                                   f"not ({n} < {low})", f"{n} != {self.pick([0, 3])}"]))
        return out

    def program(self):
        top, env = [], []
        lines = ["global {"]
        for _ in range(self.rng.randint(1, 4)):
            t = self.int_type()
            if self.chance(0.4):
                t = f"{self.pick(['panic u8', 'panic i64', 'i64 in 0..5', 'clamp i8'])}[{self.pick([4, 5, 10])}]"
            n = self.fresh("g")
            first = re.search(r"in (-?\d+)\.\.", t)
            lines.append(f"    ngc {t} {n}{' = ' + first[1] if first and '[' not in t else ''};")
            env.append((n, t, True))
        lines.append("}")
        top = ["\n".join(lines)]
        self.spoilers, self.editors = {}, {}
        for n, t, _ in env:
            if "[" not in t:
                self.spoilers[n] = self.fresh("s")
                top.append(f"ngc bool {self.spoilers[n]}() {{ {n} = {self.highest(t)}; ret true; }}")
        for _ in range(self.rng.randint(1, 3)):
            params, inside = [], list(env)
            for _ in range(self.rng.randint(0, 3)):
                how = self.pick(["", "", "read", "edit"])
                t = self.int_type()
                if how and self.chance(0.6):
                    t = f"{self.pick(['panic u8', 'panic i64', 'i64 in 0..5', 'clamp i8'])}[{self.pick(['', '4', '5'])}]"
                n = self.fresh("p")
                params.append((how, t, n))
                inside.append((n, t, how != "read"))
            result = self.pick(["bool", "void", self.int_type(), self.int_type()])
            end = re.search(r"in (-?\d+)\.\.", result)
            self.leave = "ret;" if result == "void" else "ret true;" if result == "bool" else f"ret {end[1] if end else 1};"
            body = self.bounded(self.block(inside, self.rng.randint(3, 7), 2, False))
            if result not in ("void", "bool") and self.chance(0.6):
                body.append(f"if (true) {{ ret {self.value(inside, self.width(result), 2)}; }}")
            f = self.fresh("f")
            clauses = []
            if self.chance(0.35):
                clauses += self.claims("requires", [(n, t, True) for _, t, n in params] + env, 1)
            if result not in ("void", "bool") and self.chance(0.6):
                clauses += self.claims("ensures", [("ret", result, True)] * 3 + inside, self.rng.randint(1, 2))
            top.append([f"ngc {result} {f}({', '.join((how + ' ' + t).strip() + ' ' + n for how, t, n in params)}) {' '.join(clauses)} {{", body, self.leave, "}"])
            self.funcs.append((f, result, [(how, t) for how, t, _ in params]))
        # main tries each function with values at the ends of its types.
        body = ["panic i64 big = 9223372036854775807;", "panic i8 byte = 127;"]
        for f, result, params in self.funcs:
            for k in range(6):
                args = []
                for how, t in params:
                    w = self.width(t)
                    n = self.fresh("v")
                    if "[" in t:
                        size = re.search(r"\[(\d*)\]", t)[1] or self.pick(["1", "4", "7"])
                        body.append(f"{t[:t.index('[')]}[{size}] {n} = 0;")
                        if self.chance(0.6):
                            body.append(f"{n}[{int(size) - 1}] = {self.pick(['3', '4'])};")
                        args.append(n)
                        continue
                    ends = re.search(r"in (-?\d+)\.\.(-?\d+)", t)
                    if ends:
                        v = str(self.pick([int(ends[1]), int(ends[2]) - 1, self.rng.randrange(int(ends[1]), int(ends[2]))]))
                    elif t in ("panic i64", "panic i8") and self.chance(0.3):
                        v = "big + 1" if w == "i64" else "byte + 1"
                    else:
                        high = {"i4": 7, "u4": 15, "i8": 127, "i32": 2147483647, "i64": 9223372036854775807, "u8": 255, "u64": 18446744073709551615}[w]
                        v = str(self.pick([0, 1, 3, 4, 5, 10, high, high] + ([-1, -high if w != "i64" else -5] if w[0] == "i" else [])))
                    body.append(f"{t} {n} = {v};")
                    args.append(n)
                body.append(f"{f}({', '.join(args)});")
        for t, e in self.editors.items():
            top.append(f"ngc void {e}(edit {t} p) {{ p = {self.highest(t)}; }}")
        top.append(["ngc panic i64 main() {", body, "ret 0;", "}"])
        return top


def write(part, deep=0, out=None, where=None, owner=None):
    """The program's text, and for each line the list and the place in it of the statement it is from."""
    for k, x in enumerate(part):
        if isinstance(x, str):
            for line in x.split("\n"):
                out.append("    " * deep + line)
                where.append(owner or (part, k))
        else:
            # A list in a block is one statement, and its inner lists are blocks.
            for j, y in enumerate(x):
                if isinstance(y, str):
                    out.append("    " * deep + y)
                    where.append((part, k))
                else:
                    write(y, deep + 1, out, where)
    return out, where


def accepted(top):
    """Takes out what frc refuses until it takes the rest. Gives how it ended, what frc prints, the source, and how many statements were taken out."""
    removed = 0
    for _ in range(60):
        lines, where = write(top, 0, [], [])
        src = "\n".join(lines) + "\n"
        status, out = check_frc.run("hol", "a.fahr", src)
        if status == 0:
            return None, out, src, removed
        m = re.match(r"a\.fahr:(\d+):\d+: error: ", out)
        if not m:
            return "frc fails", out[:300], src, removed
        part, k = where[int(m[1]) - 1]
        if part is top or k >= len(part):
            return "refused", "", src, removed
        del part[k]
        removed += 1
    return "refused", "", src, removed


def attempt(seed):
    end, out, src, removed = accepted(Maker(seed).program())
    if end == "refused":
        return seed, None, "refused", src, removed
    if end:
        return seed, end, out, src, removed
    try:
        run_hol.run(out, steps=300_000)
    except run_hol.Rejected as e:
        return seed, "REJECTED", str(e), src, removed
    except run_hol.Stopped:
        return seed, None, "stopped", src, removed
    except run_hol.TooLong:
        return seed, None, "too long", src, removed
    return seed, None, "ran", src, removed


def main():
    sys.setrecursionlimit(20000)
    args = sys.argv[1:]

    def option(name, default):
        return int(args[args.index(name) + 1]) if name in args else default
    count, seed, jobs = option("--count", 200), option("--seed", 1), option("--jobs", max(2, (os.cpu_count() or 2) // 2))
    if "--no-build" not in args:
        check_frc.build()
    ends, bad, removed, lines = {}, [], 0, 0
    with ProcessPoolExecutor(jobs) as pool:
        for s, wrong, end, src, gone in pool.map(attempt, range(seed * 1_000_000, seed * 1_000_000 + count)):
            removed += gone
            if wrong:
                bad.append(f"seed {s}: {wrong}: {end}\n{src}")
            else:
                ends[end] = ends.get(end, 0) + 1
                lines += src.count("\n") if end != "refused" else 0
    if bad:
        sys.exit("\n".join(bad[:5]) + f"\n{len(bad)} of {count} programs that frc takes go wrong, {ends}")
    print(f"proofs: {count} made-up programs, {lines} lines that frc takes, {removed} statements refused on the way. None goes wrong: {ends}")


if __name__ == "__main__":
    main()

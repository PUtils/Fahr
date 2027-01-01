#!/usr/bin/env python3
"""Tests that the code frc writes does what the definition says. The definition is run as tests/run_hol.py has it, on what frc prints in HOL4's form.

- Each operation, cast and comparison, in each mode, on each integer type and on some ranges, with numbers at the ends of the types and past them.
- The programs that check_proofs.py makes up, each printing what its functions give back and what is in its variables.
- tests/structs.fahr, with structs, arrays and texts going everywhere they can, and tests/kept.fahr, about what is kept in registers.
- Made-up programs of str methods on hard characters, and tests/strs.fahr, against the definition.
- Made-up values hashed by each method, against tests/hashes.py, and tests/hash.fahr.
- Made-up bytes decoded and text encoded, in each encoding, against tests/whatwg.py, and tests/codec.fahr.
- tests/recursion.fahr checks itself, and ends with Undefined. tests/each.fahr, with for ... in over arrays and str, tests/switch.fahr and tests/enums.fahr give what they should.
- Life, the fire and tests/shared.fahr have to give what microFahr's compiler makes of the same source, and tests/own.fahr checks itself.

usage: check_code.py [--count N] [--seed S] [--jobs N] [--no-build]
MFAHR is where microFahr's nfas and mfrun are, and otherwise they are looked for next to this repository.
"""
import os
import random
import re
import struct
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

import check_frc
import check_proofs
import hashes
import whatwg
import run_hol

ROOT = check_frc.ROOT
sys.path.insert(0, os.path.join(ROOT, "hol"))
TOOLS = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))

# Programs that have to print what is given here, and end with that code
GIVES = {
    "assert.fahr": (126, "ok\n"),
    "clock.fahr": (0, "mono_ok=true wall_ok=true\n"),
    "each.fahr": (5, "103\n63 7\n104 233 111 128512 x\n65\n66\n0\n"),
    "enums.fahr": (0, "75 6 0 1000\n7 -2 9 -1\n1205\n"),
    "fallbacks.fahr": (0, "20 99 53 -99 yes no ok 31 err no such item\n"),
    "floats.fahr": (0, "4591870180066957722 4936209963552724370 4638387860618067575 4534972062662729065 9223372036854775808 4599075939470750516\n1036831949 1050253722 1051372203 4615063718147915776 true false true false\n2 -2 4 3 -3 -2 -3 -2 -3 1 -3 3 true false true\n4895412794951729152 1509949440 1568669697 -7 -21\n"),
    "generics.fahr": (0, "-1 0 200 -2 13 3 true 42 250 250 81 81\n"),
    "goto.fahr": (0, "111\n6\n"),
    "funvals.fahr": (0, "42\n42\n40\n10\n"),
    "lists.fahr": (0, "(0)\n0 10 20 30 40 (5)\ntrue false true\n0 10 15 20 30 40 99 (7)\n10 99 -1 -1\n10 15 20 30 40 99 (6)\n20 30 40 60 80 198 100 (7)\n30 40 60 80 198 (5)\n(0)\n-1\n2 1 0 (3)\n3912 3\n11 2 2\n2\n5 true 170141183460469231731687303715884105727 2 66 3 103\n"),
    "stuck.fahr": (124, "waiting\n"),
    "threads.fahr": (0, "total 190\nmain sends 0\nping 0\nmain sends 10\nping 10\nmain sends 110\nping 110\nx 1110\ntrue false 1\n100 1100 2100 3100 4100 \nsquares 285\n"),
    "futures.fahr": (0, "note 1\nouter 1 starts\nouter 2 starts\ninner 1\ninner 2\nouter 2 got 102\nouter 1 got 101\nx 204 y 202\ninner 1\ninner 2\ninner 3\nall 101 102 103\nnote 7\nnote 8\nodd and half\ntotal 14950\nload 3\nv 4\nload 7\ncaught 70\nbefore\ncheck 0\nload 2\ntick 1\ncheck threw true\ncheck 1\nload 9\ntick 2\ntick done\ncheck done\nload threw 90\nload 8\nboth threw 80\nworker 530 main 103\n"),
    "futures_gc.fahr": (0, "build 1\nbuild 2\ngot 101 102\nheavy 500 510\nv 4\ncaught 70\n"),
    "pointers.fahr": (0, "global 80 2\nsum 55\nfreed\nagain\nlinked 5\nword 21\narena 78000\nmerged 255\nsame true true true\nsmall 11 55 -1\nblocks 51 1 true true\ntext hello there .\njumps 2001\ncaught 6000\ntoo big\n"),
    "gc.fahr": (0, "count 101 total 151500\nwide 2449965000\nworker 3 21003\nworker 2 21002\nworker 1 21001\n"),
    "defrag.fahr": (0, "list 20100 20100 12216 0\ntable 3267 34 3267 34 3267 34 0 100\nbig 2415 2415 2415 2415\n"),
    "list_values.fahr": (0, "18729000 101\n"),
    "split_join.fahr": (3, "[a][b][c] 3\n[a][][b][] 4\n[][a] 2\n[] 1\n[h][\u00e9][l][l][o] 5\n 0\n[one][two][three] 3\n[no sep here] 1\n<to><be><or>\n<><a>\n<x><y><>\n<ab>\nada, bob, carol\nxy ADA-BOB-CAROL\nann & ben\n"),
    "list_text.fahr": (0, "ada bob a rather long name carol dave! 5\nada dave! 4\n1=one 2=two 3=three and more three and more 3\n"),
    "nested.fahr": (0, "ann ben cy 51000\n"),
    "map_edit.fahr": (0, "1:21 2:42 5,7\n"),
    "map_text.fahr": (0, "ada=37 bob=42 a much longer name than eight bytes=7 37 42 -1 3 true\n42 2 false 100 v77\n"),
    "sort.fahr": (0, "-3 0 1 1 4 5 7 9 \n-3 0 1 1 4 5 7 9 \n-3 0 1 1 4 5 7 9 \n-3 0 1 1 4 5 7 9 \n9 7 5 4 1 1 0 -3 \n0 7 99 200 255 \napp apple fig pear \na b c a b c \n0 1 2 2 4 8 9 9 8 4 2 2 1 0 \n"),
    "sort_random.fahr": (0, "arrays true\nlist true 500\n[kiwi][kiwi][banana][apple][]\n3\n"),
    "sort_copy.fahr": (0, "5 -3 9 1 4 0 -3 0 1 4 5 9 -3 0 1 4 5 9 \n4 1 3 2 0 5 -3 0 1 4 5 9 \n3 1 2 1 2 3 \n"),
    "sort_by.fahr": (0, "[][a][bb][ccc][dddd]\n10 10 9 9 8 7 7 6 6 5 5 4 3 3 2 2 1 1 0 0 \n10 10 9 9 8 7 7 6 6 5 5 4 3 3 2 2 1 1 0 0 \n"),
    "sort_options.fahr": (0, "4 1 3 0 2 5 0 2 5 1 3 4 0 2 5 1 3 4 5 4 3 2 1 0 \n"),
    "float_mod.fahr": (0, "4609434218613702656\n13832806255468478464\n9221120237041090560\n9223372036854775808\n4591870180066957682\n2\n4608308318706860032\n"),
    "sort_memory.fahr": (0, "fixed true\nstable true\n0 1 3 3 7 7 12 30 49 49 30 12 7 7 3 3 1 0 \nfloats sorted\nopen true\n"),
    "sort_drop.fahr": (0, "apple fig\ndone\n"),
    "catch_undefined.fahr": (7, ""),
    "round_to.fahr": (0, "4611686018427387904 9223372036854775808 13837309855095848960 4619567317775286272 4965913770331839924 \n4 255 0 2 127 9223372036854775807 18446744073709551615\n0 0 328 0\n"),
    "array_literal.fahr": (0, "1 2 3 4 5 ab a longer one 7 8 9 \n"),
    "c_strings.fahr": (0, "104 111 0 5\n-61 -87 33 0 0 4\n97 0 0 1\n106 5\n"),
    "struct_literals.fahr": (15, "1 2 20 5 10\n20 1 25\n2 two\nada 7 99 true\n-1 -2 1\n"),
    "owned.fahr": (0, "1001000 5 5 8\n"),
    "maps.fahr": (0, "1:10 3:30 (2)\n1:11 3:30 2:20 (3)\n30 -1 true false\n3:31 2:20 9:0 (3)\n0 false 0\n20000 199990000\n10000 10000 0 true false\n-3=(1,2) 100=(3,4) -128=(5,6) 3 2\ntrue=300 false=225 \n"),
    "methods.fahr": (0, "9 27 30 14 37 11 10\n"),
    "numbered.fahr": (0, "2 404 418 true -1 no no fine\n"),
    "options.fahr": (0, "n none ok 7 err 8\nok 30 err too big err too big some 10 none none\n"),
    "throws.fahr": (0, "[one is bad] no throw thrown 7 1048 fine 10 caught too big\n"),
    "over.fahr": (0, "-32536 32767 4 255\n-32536 4 32767\n"),
    "sizes.fahr": (0, "64 40 5 8 6 128 8\n255 -1 -7 18446744073709551614\n340282366920938463463374607431768211455 115792089237316195423570985008687907853269984665640564039457584007913129639934 -1\n2147483648 -2147483648 255 2658455991569831745807614120560689153\n"),
    "switch.fahr": (0, "101 1 1 1 99 -5 99\n1 2 2 0\n105 1 2\nok not found other 0 1 -1 57\n"),
}
LIMIT = int(os.environ.get("LIMIT", "60"))      # seconds for one program

# Prints a number as 9 bytes: whether it is one, and its low 64 bits.
SHOW = """host void print(read panic u8[] text) = 1;
ngc void show_u(panic u64 v) {
    panic u8[9] line = 0;
    modulo u64 left = v;
    line[0] = 'n';
    for (panic i64 i = 1; i < 9; i++) {
        line[i] = (left % 256) as modulo u8;
        left = left / 256;
    }
    print(line);
}
ngc void show(panic i64 v) {
    if (v is Undefined) {
        print("Undefined");
        ret;
    }
    show_u(v as modulo u64);
}
"""


def run_code(src, options="", argv=None):
    """Compiles and runs a program. Gives its exit code, what it printed, and what the runner said."""
    status, out = check_frc.run(f"asm {options}", "a.fahr", src)
    if status:
        return None, b"", out
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "a")
        with open(path + ".nfahr", "w", encoding="utf8") as f:
            f.write(out)
        r = subprocess.run([os.path.join(TOOLS, "nfas"), path + ".nfahr", "-o", path + ".nfb"], capture_output=True, text=True, check=False)
        if r.returncode:
            return None, b"", "nfas: " + r.stderr + r.stdout
        with open(os.path.join(TOOLS, "mfrun"), "rb") as f, open(path + ".nfb", "rb") as g:
            data, code = f.read(), g.read()
        with open(path, "wb") as f:
            f.write(data + code + len(code).to_bytes(8, "little") + b"MFAHRBIN")
        os.chmod(path, 0o755)
        try:
            r = subprocess.run([path] + (argv or []), capture_output=True, timeout=LIMIT, check=False)
        except subprocess.TimeoutExpired:
            return None, b"", "it does not end"
    return r.returncode, r.stdout, r.stderr.decode(errors="replace")


def compare(src, hol, steps=2_000_000):
    """None if the code does what the definition says, and otherwise how they differ."""
    want, printed = None, b""
    try:
        want, printed = run_hol.run(hol, steps=steps)
    except run_hol.Stopped:
        want = "stopped"
    except run_hol.TooLong:
        return "too long", False
    except run_hol.Rejected as e:
        return f"the definition rejects it: {e}", True
    code, out, said = run_code(src)
    if want == "stopped":
        return ("stopped", False) if code == 126 and not said else (f"it has to stop, and gives {code}: {said}", True)
    low = 0 if want is run_hol.UNDEFINED else want % 256
    if code != low or out != printed:
        at = next((i for i in range(min(len(out), len(printed))) if out[i] != printed[i]), min(len(out), len(printed)))
        return f"exit {code} and not {low}, printed {len(out)} bytes and not {len(printed)}, the first other one is {at}: {out[at - at % 9:][:9]!r} and not {printed[at - at % 9:][:9]!r}. {said}", True
    return "ran", False


# ---- Each operation ----

BITS = {"i8": 8, "i16": 16, "i32": 32, "i64": 64, "u8": 8, "u16": 16, "u32": 32, "u64": 64, "i4": 4, "u4": 4, "i128": 128, "u128": 128, "i256": 256, "u256": 256}


# A shift by a number is by less than the narrowest width, and one by b is tested first.
BIT_OPS = ["&&", "||", "^", "~", "<< 3", ">> 1", "<<| 3", "|>> 2", "<< b", ">> b"]
# x#b, x##b, and x with ##b = b > 0
ONE_BIT = ["#", "##", "with"]


def shown(e, w):
    # More than a word is shown as what is left after dividing by 2 to the 61, less 1.
    if BITS[w] > 64:
        return f"show(({e} % 2305843009213693951) as panic i64);"
    return f"show_u({e});" if w == "u64" else f"show({e} as panic i64);" if w != "i64" else f"show({e});"


def operations(seed):
    """A program that tries one integer type: what goes in comes from arrays, so frc knows nothing about it but its type, and tests keep out what it would refuse."""
    rng = random.Random(seed)
    w = list(BITS)[seed % len(BITS)]
    n, minus = BITS[w], w[0] == "i"
    low, high = (-(1 << n - 1), (1 << n - 1) - 1) if minus else (0, (1 << n) - 1)
    frc_low, frc_high = -(1 << 61) + 2, (1 << 61) - 2
    ends = [low + 1, low + 2, -1, 0, 1, 2, 3, 7, high // 2, high // 2 + 1, high - 1, high, rng.randint(low, high), rng.randint(low, high), rng.randint(max(low, -100), min(high, 100))]
    ends = list(dict.fromkeys(v for v in ends if low < v <= high or v == low == 0))
    ranges = []
    for _ in range(3):
        a, b = sorted(rng.sample(sorted({max(low, frc_low), max(low, -300), max(low, -7), 0, 1, 5, min(high, 10), min(high, 100), min(high, 1000), min(high, frc_high), rng.randint(max(low, frc_low), min(high, frc_high))}), 2))
        ranges.append(f" in {a}..{b}")
    lines = [SHOW]
    source = rng.choice(["modulo", "modulo", "panic", "clamp"])
    fill = []
    for i, v in enumerate(ends):
        # frc reads no number below -2 to the 61.
        fill.append(f"    xs[{i}] = {v};" if v > frc_low else f"    xs[{i}] = {-v};\n    xs[{i}] = 0 - xs[{i}];")
    if source != "panic" and minus:
        # The lowest number, which only these have a place for
        fill.append(f"    xs[{len(ends)}] = {high};\n    xs[{len(ends)}] = -1 - xs[{len(ends)}];")
        ends.append(low)
    elif source == "panic" and minus:
        fill.append(f"    xs[{len(ends)}] = {high};\n    xs[{len(ends)}]++;")
        ends.append(None)
    count = len(ends)
    lines.append(f"global {{ ngc {source} {w}[{count}] xs; }}")
    tests, calls = [], []
    plain = ["modulo", "clamp", "wassertive"] + (["panic"] if minus else [])
    for k in range(6):
        mode = rng.choice(plain)
        dest = f"{mode} {w}" + (rng.choice(ranges + [""]) if mode != "panic" else "")
        known = source == "panic" and minus and mode != "panic"
        a, b = f"a{k}", f"b{k}"
        guard = f"    if ({a} is Undefined or {b} is Undefined) {{ ret; }}\n" if known else ""
        body, first = guard, re.search(r"in (-?\d+)", dest)
        for op in rng.sample(["+", "-", "*", "+ a +", "* a -", "- b *", "neg", "/", "%"], 4) + rng.sample(BIT_OPS, 3) + rng.sample(ONE_BIT, 1):
            if op in ONE_BIT:
                # A bit is read from a number that is not Undefined, and with # its number is tested to be inside the type.
                test = f"{b} >= 0 and {b} < {n}" if op == "#" else "true"
                if source == "panic" and minus:
                    test = f"not ({a} is Undefined) and not ({b} is Undefined) and {test}"
                if op == "with":
                    inner = f"        {source} {w} t{k} = {a} with ##{b} = {b} > 0;\n        {shown(f't{k}', w)}\n"
                else:
                    inner = f"        show({a}{op}{b} ? 1 : 0);\n"
                body += f"    if ({test}) {{\n{inner}    }}\n"
                continue
            if op in BIT_OPS:
                e = f"~{a}" if op == "~" else f"{a} {op}" if op[-1].isdigit() else f"{a} {op.replace('b', b)}" if op[-1] == "b" else f"{a} {op} {b}"
            else:
                e = f"{a} {op} {b}" if len(op) == 1 else f"-{a}" if op == "neg" else f"{a} {op.replace('a', a).replace('b', b)} {b}"
            # frc only sees that a divisor is not 0 from which side of 0 it is on, and that a shift is by less than the width from a test.
            tests_of = ["true"]
            if op[-1] == "b" and op in BIT_OPS:
                tests_of = [f"{b} >= 0 and {b} < {n}"]
                if source == "panic" and minus:
                    tests_of = [f"not ({b} is Undefined) and {t}" for t in tests_of]
            if op in "/%":
                tests_of = [f"{b} > 0"] + ([f"{b} < 0"] if minus else [])
                if source == "panic" and minus:
                    tests_of = [f"not ({b} is Undefined) and {t}" for t in tests_of]
            if rng.random() < 0.2:
                e = f"({e}) * 3 - {a}" if op not in "/%" else f"({e}) + {a}"
            inner = f"        {dest} r{k} = {first[1] if first else 0};\n        r{k} = {e};\n        {shown(f'r{k}', w)}\n"
            body += "".join(f"    if ({t}) {{\n{inner}    }}\n" for t in tests_of)
        other = rng.choice(list(BITS))
        cast_mode = rng.choice(["modulo", "clamp", "wassertive"] + (["panic"] if other[0] == "i" else []))
        if not (source == "panic" and minus and cast_mode != "panic" and not known):
            body += f"    {cast_mode} {other} c{k} = {a} as {rng.choice([cast_mode + ' ', ''])}{other};\n    {shown(f'c{k}', other)}\n"
        if known or not (source == "panic" and minus):
            signs = rng.sample(["<", "<=", ">", ">=", "==", "!="], 3)
            body += "".join(f"    show({a} {s} {b} ? 1 : 0);\n" for s in signs) + f"    show({a} in {b}..{rng.randint(0, min(100, high))} ? 1 : 0);\n"
        tests.append(f"ngc void f{k}({source} {w} {a}, {source} {w} {b}) {{\n{body}}}")
        calls.append(f"            f{k}(xs[i], xs[j]);")
    lines += tests
    lines.append("ngc panic i64 main() {\n" + "\n".join(fill) + f"\n    for (panic i64 i = 0; i < {count}; i++) {{\n        for (panic i64 j = 0; j < {count}; j++) {{\n" + "\n".join(calls) + "\n        }\n    }\n    ret 0;\n}")
    src = "\n".join(lines) + "\n"
    status, hol = check_frc.run("hol", "a.fahr", src)
    if status:
        return seed, f"frc refuses it: {hol}", True, src
    return seed, *compare(src, hol, 20_000_000), src


# ---- Made-up programs ----

def loud(maker, top):
    """Has main print what each function gives back, what it wrote, and the globals at the end."""
    body = top[-1][1]
    out = []
    results = {f: t for f, t, _ in maker.funcs}
    passes = {f: p for f, _, p in maker.funcs}

    def all_of(n, t):
        w = maker.width(t)
        if "[" not in t:
            return [shown(n, w)]
        i = maker.fresh("i")
        return [[f"for (panic i64 {i} = 0; {i} < {n}.len; {i}++) {{", [shown(f"{n}[{i}]", w)], "}"]]
    for line in body:
        m = re.fullmatch(r"(\w+)\((.*)\);", line) if isinstance(line, str) else None
        if not m or m[1] not in results:
            out.append(line)
            continue
        t = results[m[1]]
        call = line[:-1]
        out.append(line if t == "void" else f"show({call} ? 1 : 0);" if t == "bool" else shown(call, maker.width(t)))
        for (how, u), a in zip(passes[m[1]], m[2].split(", ")):
            if how == "edit":
                out += all_of(a, u)
    for n, t in re.findall(r"(?m)^    ngc (.*?) (g_\d+)\b", top[0]):
        out += all_of(t, n)
    top[-1][1][:] = out
    return [SHOW.rstrip("\n")] + top


def made_up(seed):
    maker = check_proofs.Maker(seed)
    top = loud(maker, maker.program())
    end, hol, src, _ = check_proofs.accepted(top)
    if end == "refused":
        return seed, "refused", False, src
    if end:
        return seed, f"{end}: {hol}", True, src
    return seed, *compare(src, hol, 300_000), src


# ---- str ----

STR_HEAD = """host void print(read str text) = 1;
ngc void line(str s) {
    print(s);
    print("|\\n");
}
"""
# Characters whose case or white space is not simple: ß and ﬁ grow, Σ becomes ς at the end of a word, İ takes a dot with it
PIECES = ["a", "b", "ab", " ", "\\t", "é", "É", "ß", "ﬁ", "Σ", "σ", "İ", "ǅ", "\\u{1F600}", "\\u{3000}", "\\u{a0}", "x", "AB", "-", "\\n"]


def strings(seed):
    """A program of str methods on short str of hard characters, each result printed."""
    rng = random.Random(seed)

    def literal():
        return '"' + "".join(rng.choice(PIECES) for _ in range(rng.randint(0, 4))) + '"'

    def points(lit):
        return len(re.sub(r"\\(u\{\w+\}|.)", "x", lit)) - 2

    names = ["a", "b", "c"]

    def number(d):
        r = rng.randint(0, 4)
        if r == 0:
            return f"({rng.randint(-6, 6)} as panic i64)"
        e = text(d + 1)
        return [f"{e}.count()", f"{e}.len", f"{e}.indexOf({text(d + 1)})", f"{e}.lastIndexOf({text(d + 1)})"][r - 1]

    def truth(d):
        e, f = text(d + 1), text(d + 1)
        return rng.choice([f"{e}.includes({f})", f"{e}.startsWith({f})", f"{e}.endsWith({f})", f"{e} == {f}", f"{e} != {f}", f"{e} < {f}",
                           f"{e} <= {f}", f"{e} > {f}", f"{e} >= {f}"])

    def text(d):
        if d >= 3:
            return rng.choice(names + [literal()])
        e = text(d + 1)
        r = rng.randint(0, 13)
        if r == 0:
            return rng.choice(names + [literal()])
        if r == 1:
            return f"{e}.{rng.choice(['upper', 'lower', 'trim', 'trimStart', 'trimEnd'])}()"
        if r == 2:
            return f"{e}.slice({rng.randint(-5, 5)}, {rng.randint(-5, 5)})"
        if r == 3:
            return f"{e}.slice({rng.randint(-5, 5)})"
        if r == 4:
            return f"{e}.repeat({rng.randint(0, 3)})"
        if r == 5:
            return f"{e}.{rng.choice(['padStart', 'padEnd'])}({rng.randint(-1, 8)}, {literal()})"
        if r == 6:
            return f"{e}.{rng.choice(['replace', 'replaceFirst', 'replaceLast'])}({text(d + 1)}, {text(d + 1)})"
        if r == 7:
            return f"{e}.replaceIndex[{rng.randint(0, 3)}]({text(d + 1)}, {literal()})"
        if r in (8, 9):
            return f"({e} + {text(d + 1)})"
        if r == 10:
            return f"({number(d)}).toStr()"
        if r == 11:
            return f"({truth(d)}).toStr()"
        return f"{e}.toStr()"

    given = {n: literal() for n in names}
    body = [f"    str {n} = {v};" for n, v in given.items()]
    for j in range(12):
        r = rng.randint(0, 9)
        if r == 0 and points(given[n := rng.choice(names)]) > 0:
            # frc proves nothing in a branch that cannot be taken, so the index is inside
            body.append(f"    panic i64 at{j} = {rng.randrange(points(given[n]))};")
            body.append(f"    if (at{j} in 0..{n}.count()) {{ line({n}.at(at{j})); }}")
        else:
            body.append(f"    line({text(0)});")
    body.append("    ret 0;")
    src = STR_HEAD + "ngc panic i64 main() {\n" + "\n".join(body) + "\n}\n"
    status, hol = check_frc.run("hol", "a.fahr", src)
    if status:
        return seed, f"frc refuses it: {hol}", True, src
    return seed, *compare(src, hol, 300_000), src


# Pieces of text for hash, as Fahr writes them and as they are
HASH_PIECES = [("a", "a"), ("ab", "ab"), (" ", " "), ("\\t", "\t"), ("é", "é"), ("ß", "ß"), ("Σ", "Σ"), ("\\u{1F600}", "\U0001F600"), ("xyzzy", "xyzzy")]
HASH_INTS = [("panic i8", "<b", -127, 127), ("panic i16", "<h", -32767, 32767), ("panic i32", "<i", -2**31 + 1, 2**31 - 1), ("panic i64", "<q", -2**60, 2**63 - 1),
             ("modulo u8", "<B", 0, 255), ("modulo u16", "<H", 0, 65535), ("modulo u32", "<I", 0, 2**32 - 1), ("modulo u64", "<Q", 0, 2**64 - 1)]


def hash_values(seed):
    """A program that hashes made-up values of many types by each method frc has, each checked against tests/hashes.py."""
    rng = random.Random(seed)

    def text():
        parts = [rng.choice(HASH_PIECES) for _ in range(rng.randint(0, 12))]
        return '"' + "".join(p[0] for p in parts) + '"', "".join(p[1] for p in parts)
    body, want = [], []
    for j in range(10):
        r = rng.randint(0, 4)
        if r == 0:
            lit, s = text()
            body.append(f"    str v{j} = {lit};")
            data = s.encode()
        elif r == 1:
            name, fmt, lo, hi = rng.choice(HASH_INTS)
            n = rng.choice([lo, hi, 0, -1 if lo < 0 else 1, rng.randint(lo, hi)])
            body.append(f"    {name} v{j} = {n};")
            data = struct.pack(fmt, n)
        elif r == 2:
            ns = [rng.randint(-2**31, 2**31 - 1) for _ in range(rng.randint(1, 5))]
            body.append(f"    panic i32[{len(ns)}] v{j} = [{', '.join(map(str, ns))}];")
            data = struct.pack(f"<{len(ns)}i", *ns)
        elif r == 3:
            ts = [text() for _ in range(rng.randint(0, 3))]
            body.append(f"    list<str> v{j} = [{', '.join(t[0] for t in ts)}];")
            data = b"".join(hashes.inner_str(t[1]) for t in ts)
        else:
            b = rng.choice([True, False])
            body.append(f"    bool v{j} = {'true' if b else 'false'};")
            data = bytes([b])
        method = rng.choice(sorted(hashes.METHODS))
        body.append(f"    print(`${{hash(v{j}, {method})}}\\n`);")
        want.append(f"{hashes.METHODS[method](data)}\n")
    src = "host void print(read str text) = 1;\nngc panic i64 main() {\n" + "\n".join(body) + "\n    ret 0;\n}\n"
    code, out, said = run_code(src)
    if (code, out) != (0, "".join(want).encode()):
        return seed, f"gives {code} and {out!r}, and should give 0 and {''.join(want)!r}. {said}", True, src
    return seed, "ran", False, src


def hash_fahr():
    """What tests/hash.fahr prints, each value's bytes written out here"""
    crc, fnv, sip, sha, S = hashes.crc32, hashes.fnv1a, hashes.siphash, hashes.sha256, hashes.inner_str
    d = "0123456789" * 6
    long = b"0123456789abcdef" * 4

    def row(i, tag, flags):
        return struct.pack("<b", i) + tag + bytes(flags)
    r0, r1 = row(1, b"\x00" + struct.pack("<h", -5), [1, 0, 1]), row(-2, b"\x01" + struct.pack("<Q", 77), [0, 0, 0])
    lines = [
        [crc(b""), crc(b"abc"), fnv(b"hello world"), fnv(b"")],
        [sip(b""), sip(b"abcdefgh"), sip(b"abcdefghijklmno")],
        [fnv(struct.pack("<i", -2)), crc(bytes([200])), sip(b"\x01"), fnv(struct.pack("<d", 1.5))],
        [fnv(struct.pack("<3h", 1, -1, 300)), fnv(S("ab") + S("c"))],
        [sip(struct.pack("<i", 7) + b"\x00" + S("ada"))],
        [crc(struct.pack("<3q", 1, 2, 3))],
        [fnv(b"\x00" + struct.pack("<q", 5)), fnv(b"\x01" + bytes([1, 2])), fnv(b"\x02"), fnv(b"\x01" + struct.pack("<q", 9)), fnv(b"\x00")],
        [crc(struct.pack("<QQ", 5, 0)), crc(b"\x0f")],
        [fnv(b"\x01"), fnv(b"\x00")],
        [crc(struct.pack("<q", -1) + S("a longer string here"))],
        [sip(r0 + r1), sip(r1)],
        [fnv(S("ada") + S("") + S("grace hopper")), fnv(b"")],
        [crc(bytes([1, 14, 7])), crc(struct.pack("<d", -0.0)), fnv((1).to_bytes(32, "little")), fnv(b"\x01" + S("bad"))],
        [(fnv(struct.pack("<q", 3)) + fnv(struct.pack("<q", 4)) * 2) & hashes.WORD],
        [sha(b"abc"), sha(d[:55].encode())],
        [sha(d[:56].encode())],
        [sha(long), sha(long * 3)],
        [sha(r0 + r1), sha(b"\x01" + struct.pack("<q", 9)) % 1000000],
    ]
    return "".join(" ".join(map(str, line)) + "\n" for line in lines)


def codec_fahr():
    """What tests/codec.fahr prints, from tests/whatwg.py"""
    out = []

    def shown(b):
        out.append("none\n" if b is None else "".join(f"{x} " for x in b) + "\n")
    high = bytes(range(128, 256))
    for name in whatwg.NAMES:
        text = whatwg.decode(high, name, "?")
        out.append(text + "|\n")
        shown(whatwg.encode(text, name))
    bad = bytes([97, 226, 130, 98, 192, 175, 237, 160, 128, 244, 144, 128, 128, 240, 159, 152])
    out += [whatwg.decode(bad, "utf8", "<?>") + "|\n", whatwg.decode(bad, "utf16le", "?") + "|\n", whatwg.decode(bad, "utf16be", "") + "|\n"]
    out.append(whatwg.decode(bytes([0, 216, 0, 216, 0, 220, 65]), "utf16le", "!") + "|\n")
    for s, name in (("\U0001F600 \u00e9 \u20ac", "utf16be"), ("", "windows1252"), ("\u0416", "windows1252")):
        shown(whatwg.encode(s, name))
    return "".join(out)


# Bytes that make UTF-8 and UTF-16 hard: leads, continuations, surrogates' halves, and a few that are never in UTF-8
CODEC_BYTES = [0, 65, 97, 127, 128, 159, 160, 191, 192, 194, 223, 224, 225, 237, 239, 240, 244, 245, 255, 216, 219, 220, 223, 0xD8, 0xDC]
CODEC_TEXT = [("a", "a"), (" ", " "), ("é", "é"), ("€", "€"), ("Ж", "Ж"), ("ß", "ß"), ("\\u{1F600}", "\U0001F600"), ("\\u{f780}", "\uf780"), ("ÿ", "ÿ"),
              ("ק", "ק"), ("ا", "ا"), ("Ω", "Ω"), ("ő", "ő")]


def codec_values(seed):
    """A program that decodes made-up bytes and encodes made-up text, in encodings picked at random, each checked against tests/whatwg.py."""
    rng = random.Random(seed)
    body, want = [], []
    for j in range(8):
        name = rng.choice(whatwg.NAMES)
        if rng.randint(0, 1):
            data = [rng.choice(CODEC_BYTES) for _ in range(rng.randint(1, 12))]
            fallback = rng.choice(["?", "", "<>", "\u00bf"])
            body.append(f"    modulo u8[{len(data)}] v{j} = [{', '.join(map(str, data))}];")
            body.append(f'    show(decode(v{j}, {name}){{"{fallback}"}});')
            want.append(whatwg.decode(bytes(data), name, fallback) + "|\n")
        else:
            parts = [rng.choice(CODEC_TEXT) for _ in range(rng.randint(0, 6))]
            body.append(f'    option<list<modulo u8>> v{j} = encode("{"".join(p[0] for p in parts)}", {name});')
            body.append(f"    shown(v{j});")
            b = whatwg.encode("".join(p[1] for p in parts), name)
            want.append("none\n" if b is None else "".join(f"{x} " for x in b) + "\n")
    head = ("host void print(read str text) = 1;\nngc void show(read str s) {\n    print(s);\n    print(\"|\\n\");\n}\n"
            "ngc void shown(read option<list<modulo u8>> o) {\n    match (o) {\n        some b => {\n"
            "            for (modulo u8 x in b.value) { print(`${x} `); }\n            print(\"\\n\");\n        }\n"
            "        none => { print(\"none\\n\"); }\n    }\n}\n")
    src = head + "ngc panic i64 main() {\n" + "\n".join(body) + "\n    ret 0;\n}\n"
    code, out, said = run_code(src)
    if (code, out) != (0, "".join(want).encode()):
        return seed, f"gives {code} and {out!r}, and should give 0 and {''.join(want)!r}. {said}", True, src
    return seed, "ran", False, src


# ---- Programs that microFahr has too ----

def fire_without_window(frames):
    """The fire, which prints its frames in place of showing them, and is closed after some."""
    with open(os.path.join(ROOT, "examples", "fire.fahr"), encoding="utf8") as f:
        src = f.read()
    src = src.replace("host panic i64 window_open(panic i64 w, panic i64 h) = 3;", "ngc panic i64 window_open(panic i64 w, panic i64 h) { ret 0; }")
    src = src.replace("host void window_show(read panic u8[] rgba) = 4;", "host void window_show(read panic u8[] rgba) = 1;")
    src = src.replace("host panic i64 poll_event(edit Event e) = 5;", f"ngc panic i64 poll_event(edit Event e) {{\n    if (shown < {frames}) {{\n        shown = shown + 1;\n        ret 0;\n    }}\n    e.kind = QUIT;\n    ret 1;\n}}")
    return src.replace("global {\n", "global {\n    ngc i64 in 0..1000000 shown;\n", 1)


def programs():
    import programs as known
    wrong = []
    for name in ("examples/life", "examples/sum_to", "tests/shared", "fire"):
        if name == "fire":
            src = fire_without_window(30)
        else:
            with open(os.path.join(ROOT, name + ".fahr"), encoding="utf8") as f:
                src = f.read()
        want = known.by_microfahr(src)
        code, out, said = run_code(src)
        if (code, out) != want:
            wrong.append(f"{name} gives {code} and {len(out)} bytes, and from mfc {want[0]} and {len(want[1])} bytes. {said}")
    with open(os.path.join(ROOT, "tests", "own.fahr"), encoding="utf8") as f:
        code, _, said = run_code(f.read())
    if code != 0:
        wrong.append(f"tests/own.fahr: its check number {code} fails. {said}")
    for name in ("structs.fahr", "kept.fahr", "strs.fahr"):
        with open(os.path.join(ROOT, "tests", name), encoding="utf8") as f:
            src = f.read()
        status, hol = check_frc.run("hol", name, src)
        end, differs = (hol, True) if status else compare(src, hol)
        if differs:
            wrong.append(f"tests/{name}: {end}")
    # A C string's bytes and the 0 at its end, as the definition has them.
    src = ("ngc panic i64 main() {\n    panic i8[7] c = c\"hi\\0x\";\n    panic i64 t = 0;\n"
           "    for (panic i64 i = 0; i < 7; i++) {\n        panic i8 b = c[i];\n        if (b is Undefined) { ret -1; }\n"
           "        t = t * 3 + (b as panic i64);\n    }\n    if (t is Undefined) { ret -2; }\n    ret t;\n}\n")
    status, hol = check_frc.run("hol", "a.fahr", src)
    end, differs = (hol, True) if status else compare(src, hol)
    if differs:
        wrong.append(f"a C string: {end}")
    for name, (want_code, want) in GIVES.items():
        with open(os.path.join(ROOT, "tests", name), encoding="utf8") as f:
            code, out, said = run_code(f.read())
        if (code, out) != (want_code, want.encode()):
            wrong.append(f"tests/{name}: gives {code} and {out!r}. {said}")
    with open(os.path.join(ROOT, "tests", "hash.fahr"), encoding="utf8") as f:
        code, out, said = run_code(f.read())
    if (code, out) != (0, hash_fahr().encode()):
        wrong.append(f"tests/hash.fahr: gives {code} and {out!r}. {said}")
    with open(os.path.join(ROOT, "tests", "codec.fahr"), encoding="utf8") as f:
        code, out, said = run_code(f.read())
    if (code, out) != (0, codec_fahr().encode()):
        wrong.append(f"tests/codec.fahr: gives {code} and {out!r}. {said}")
    with open(os.path.join(ROOT, "tests", "recursion.fahr"), encoding="utf8") as f:
        code, out, said = run_code(f.read(), "r2u70")
    if (code, out) != (70, b"Undefined\n"):
        wrong.append(f"tests/recursion.fahr: gives {code} and {out!r}. {said}")
    # The definition's form has no characters past ASCII yet.
    code, out, said = run_code('host void print(read panic u8[] text) = 1;\n' + r'ngc panic i64 main() { print("é\u{e9}\u{20ac}\u{1F600}\0\\\""); ret 3; }')
    if (code, out) != (3, 'éé€😀\0\\"'.encode()):
        wrong.append(f"a text with characters past ASCII gives {code}, {out!r}. {said}")
    # The entry reads its parameters from the command line (by position).
    arg_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(str name, modulo i64 count, bool loud) {\n"
               "    print(`${name} ${count} ${loud}\\n`);\n    ret 0;\n}\n")
    for argv, want in ((["hi", "7", "true"], (0, b"hi 7 true\n")),
                       (["w", "-3", "false"], (0, b"w -3 false\n")),
                       (["hi", "7"], (2, b"bad arguments\n")),
                       (["hi", "x", "true"], (2, b"bad arguments\n"))):
        code, out, said = run_code(arg_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the entry with arguments {argv} gives {code}, {out!r}, not {want}. {said}")
    # The same entry read by name, which is chosen when the first argument begins with --.
    for argv, want in ((["--name", "hi", "--count", "7", "--loud", "true"], (0, b"hi 7 true\n")),
                       (["--count", "7", "--name", "hi", "--loud"], (0, b"hi 7 true\n")),
                       (["--name", "hi", "--count", "7"], (0, b"hi 7 false\n")),
                       (["--name", "hi", "--count", "7", "--bogus", "x"], (2, b"bad arguments\n")),
                       (["--name", "hi", "--count"], (2, b"bad arguments\n")),
                       (["--count", "7", "--loud"], (2, b"bad arguments\n"))):
        code, out, said = run_code(arg_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the entry by name {argv} gives {code}, {out!r}, not {want}. {said}")
    # An out-of-range integer argument is rejected, not truncated to the parameter's width.
    rng_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(panic i8 x) {\n"
               "    print(`${x}\\n`);\n    ret 0;\n}\n")
    for argv, want in ((["100"], (0, b"100\n")),
                       (["-128"], (0, b"-128\n")),
                       (["200"], (2, b"bad arguments\n")),
                       (["-200"], (2, b"bad arguments\n"))):
        code, out, said = run_code(rng_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the i8 entry with arguments {argv} gives {code}, {out!r}, not {want}. {said}")
    # A float argument is parsed (observed by scaling and rounding to an integer).
    flt_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(f64 x) {\n"
               "    panic i64 n = round(x * 1000.0, close);\n"
               "    print(`${n}\\n`);\n    ret 0;\n}\n")
    for argv, want in ((["3.14"], (0, b"3140\n")),
                       (["-2.5"], (0, b"-2500\n")),
                       (["1.5e3"], (0, b"1500000\n")),
                       (["abc"], (2, b"bad arguments\n")),
                       (["1.2.3"], (2, b"bad arguments\n"))):
        code, out, said = run_code(flt_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the f64 entry with arguments {argv} gives {code}, {out!r}, not {want}. {said}")
    # A result<T, str> entry: ok exits 0 with no output, err prints its message and exits 1.
    res_src = ("host void print(read str text) = 1;\n"
               "ngc result<panic i64, str> main(str mode) {\n"
               "    if (mode.len == 3) { ret err(\"it went bad\\n\"); }\n"
               "    ret ok(0);\n}\n")
    for argv, want in ((["fine"], (0, b"")),
                       (["bad"], (1, b"it went bad\n")),
                       (["--mode", "bad"], (1, b"it went bad\n")),
                       (["--mode", "fine"], (0, b""))):
        code, out, said = run_code(res_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the result entry {argv} gives {code}, {out!r}, not {want}. {said}")
    # A trailing list<str> collects the remaining positional arguments, or every --name by name.
    lst_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(list<str> files) {\n"
               "    for (str f in files) { print(f); print(\"\\n\"); }\n    ret 0;\n}\n")
    for argv, want in ((["a", "b", "c"], (0, b"a\nb\nc\n")),
                       ([], (0, b"")),
                       (["--files", "a", "--files", "b"], (0, b"a\nb\n")),
                       (["--files"], (2, b"bad arguments\n"))):
        code, out, said = run_code(lst_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the list entry {argv} gives {code}, {out!r}, not {want}. {said}")
    # A fixed parameter before a trailing list takes the first argument; the list takes the rest.
    mix_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(str cmd, list<str> rest) {\n"
               "    print(cmd); print(\":\\n\");\n"
               "    for (str r in rest) { print(r); print(\"\\n\"); }\n    ret 0;\n}\n")
    for argv, want in ((["run", "a", "b"], (0, b"run:\na\nb\n")),
                       (["run"], (0, b"run:\n")),
                       ([], (2, b"bad arguments\n")),
                       (["--cmd", "run", "--rest", "a", "--rest", "b"], (0, b"run:\na\nb\n"))):
        code, out, said = run_code(mix_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the fixed-plus-list entry {argv} gives {code}, {out!r}, not {want}. {said}")
    # A list of integers: each element is parsed and range-checked like a scalar argument.
    num_src = ("host void print(read str text) = 1;\n"
               "ngc panic i64 main(list<panic i64> nums) {\n"
               "    panic i64 sum = 0;\n"
               "    for (panic i64 n in nums) { sum = sum + n; }\n"
               "    print(`${sum}\\n`);\n    ret 0;\n}\n")
    for argv, want in ((["3", "4", "5"], (0, b"12\n")),
                       (["3", "x", "5"], (2, b"bad arguments\n"))):
        code, out, said = run_code(num_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"the integer-list entry {argv} gives {code}, {out!r}, not {want}. {said}")
    # args() gives every command-line argument as a list<str>, in order, in any function.
    args_src = ("host void print(read str text) = 1;\n"
                "ngc panic i64 main() {\n"
                "    list<str> xs = args();\n"
                "    for (str a in xs) { print(\"<\"); print(a); print(\">\\n\"); }\n    ret 0;\n}\n")
    for argv, want in ((["one", "two", "three"], (0, b"<one>\n<two>\n<three>\n")),
                       ([], (0, b"")),
                       (["", "x"], (0, b"<>\n<x>\n"))):
        code, out, said = run_code(args_src, argv=argv)
        if (code, out) != want:
            wrong.append(f"args() {argv} gives {code}, {out!r}, not {want}. {said}")
    # args() works in a helper and is returned from one, and it reads the same buffer as a list parameter.
    helper_src = ("host void print(read str text) = 1;\n"
                  "ngc list<str> grab() { ret args(); }\n"
                  "ngc panic i64 main(list<str> files) {\n"
                  "    for (str f in files) { print(\"f:\"); print(f); print(\"\\n\"); }\n"
                  "    list<str> xs = grab();\n"
                  "    for (str a in xs) { print(\"a:\"); print(a); print(\"\\n\"); }\n    ret 0;\n}\n")
    code, out, said = run_code(helper_src, argv=["p", "q"])
    if (code, out) != (0, b"f:p\nf:q\na:p\na:q\n"):
        wrong.append(f"args() in a helper gives {code}, {out!r}. {said}")
    # A list that a call gives back, args() among them, is put in a variable before it is used.
    loose_src = ("host void print(read str text) = 1;\n"
                 "ngc panic i64 main() {\n"
                 "    for (str a in args()) { print(a); }\n    ret 0;\n}\n")
    code, out, said = run_code(loose_src)
    if code is not None or "put in a variable" not in said:
        wrong.append(f"a loose args() is refused with a message about a variable, not {said!r}")
    # An entry that gives back a value which is not a word, a void, or a result<T, str> prints it as text and exits 0.
    # A float is a plain decimal with no exponent and trailing zeros trimmed, but always one digit after the point.
    for ret, expr, want in (("f64", "3.14", b"3.14"), ("f64", "-2.5", b"-2.5"), ("f64", "1000000.0", b"1000000.0"),
                            ("f64", "0.0", b"0.0"), ("f64", "0.05", b"0.05"), ("f64", "42.0", b"42.0"),
                            ("bool", "true", b"true"), ("bool", "false", b"false"), ("str", '"hi there"', b"hi there")):
        src = f"host void print(read str text) = 1;\nngc {ret} main() {{ ret {expr}; }}\n"
        code, out, said = run_code(src)
        if (code, out) != (0, want):
            wrong.append(f"an entry giving {expr} ({ret}) prints {code}, {out!r}, not {want!r}. {said}")
    # A struct prints as Name{field: value, ...}, each field by the same rules, nested structs included.
    struct_src = ("host void print(read str text) = 1;\n"
                  "struct Point { panic i64 x; f64 y; bool on; }\n"
                  "ngc Point main() { Point p = 0; p.x = 3; p.y = -2.5; p.on = true; ret p; }\n")
    code, out, said = run_code(struct_src)
    if (code, out) != (0, b"Point{x: 3, y: -2.5, on: true}"):
        wrong.append(f"a struct entry prints {code}, {out!r}, not Point{{...}}. {said}")
    nested_src = ("host void print(read str text) = 1;\n"
                  "struct Inner { panic i64 a; }\nstruct Outer { Inner i; bool b; }\n"
                  "ngc Outer main() { Outer o = 0; o.i.a = 9; o.b = false; ret o; }\n")
    code, out, said = run_code(nested_src)
    if (code, out) != (0, b"Outer{i: Inner{a: 9}, b: false}"):
        wrong.append(f"a nested struct entry prints {code}, {out!r}, not Outer{{...}}. {said}")
    # A plain enum prints its case's name.
    enum_src = ("host void print(read str text) = 1;\n"
                "enum Color { red, green, blue }\n"
                "ngc Color main() { ret Color.green; }\n")
    code, out, said = run_code(enum_src)
    if (code, out) != (0, b"green"):
        wrong.append(f"an enum entry prints {code}, {out!r}, not green. {said}")
    return wrong


def main():
    sys.setrecursionlimit(20000)
    args = sys.argv[1:]

    def option(name, default):
        return int(args[args.index(name) + 1]) if name in args else default
    count, seed, jobs = option("--count", 200), option("--seed", 1), option("--jobs", max(2, (os.cpu_count() or 2) // 2))
    if "--no-build" not in args:
        check_frc.build()
    bad = programs()
    said = []
    for kind, how, many in (("operations", operations, max(8, count // 2)), ("str", strings, max(8, count // 2)), ("hash", hash_values, max(8, count // 4)),
                              ("codec", codec_values, max(8, count // 4)),
                              ("made-up programs", made_up, count)):
        ends = {}
        with ProcessPoolExecutor(jobs) as pool:
            for s, end, wrong, src in pool.map(how, range(seed * 1_000_000, seed * 1_000_000 + many)):
                if wrong:
                    bad.append(f"{kind}, seed {s}: {end}\n{src}")
                else:
                    ends[end] = ends.get(end, 0) + 1
        said.append(f"{kind}: {ends}")
    if bad:
        sys.exit("\n".join(bad[:3]) + f"\n{len(bad)} wrong. " + ", ".join(said))
    print("code: what frc compiles does what the definition says. " + ", ".join(said))


if __name__ == "__main__":
    main()

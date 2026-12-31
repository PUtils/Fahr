#!/usr/bin/env python3
"""The routines frc's code calls for str, from lib/str.mfahr.

usage: make.py [--test | --check]

Without --test it compiles str.mfahr with mfc and writes frc/strcode.mfahr, which has each routine's nanoFahr assembly, with its labels made frc's own, and
the Unicode tables the routines are given. --test runs each routine on many inputs and checks what it gives against Python's own str, which has the same
case mappings as hol/fahrStrScript.sml.

MFC is microFahr's compiler, and MFAHR the folder with its nfas and nfrun.
"""
import os
import random
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "hol"))
import unicode  # noqa: E402

TOOLS = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))
MFC = os.environ.get("MFC", os.path.join(TOOLS, "mfc"))
LIB = os.path.join(HERE, "str.mfahr")
OUT = os.path.join(ROOT, "frc", "strcode.mfahr")


def tab_values():
    """The tables as the one array the routines take: the counts, then each table."""
    t = unicode.tables()
    order = ["upper_runs", "upper_more", "lower_runs", "lower_more", "cased", "ignorable", "white"]
    out = [len(t[k]) for k in order]
    for k in order:
        for e in t[k]:
            if k.endswith("_more"):
                c, m = e
                out += [c] + m + [0] * (3 - len(m))
            else:
                out += list(e)
    return out


def library():
    """str.mfahr without its main"""
    src = open(LIB, encoding="utf8").read()
    return src[:src.rindex("i64 main()")]


# ---- Testing against Python ----

WHITE = "".join(chr(c) for c in range(0x110000) if not 0xD800 <= c < 0xE000 and unicode.white(chr(c)))


def clip(i, n):
    return max(0, n + i) if i < 0 else min(i, n)


def scan(p, s):
    if p == "":
        return list(range(len(s) + 1))
    out, i = [], 0
    while i <= len(s) - len(p):
        if s.startswith(p, i):
            out.append(i)
            i += len(p)
        else:
            i += 1
    return out


def swap(s, p, t, keep):
    if p == "":
        out = []
        for k in range(len(s) + 1):
            if keep(k):
                out.append(t)
            if k < len(s):
                out.append(s[k])
        return "".join(out)
    out, i, k = [], 0, 0
    while i < len(s):
        if s.startswith(p, i):
            out.append(t if keep(k) else p)
            k += 1
            i += len(p)
        else:
            out.append(s[i])
            i += 1
    return "".join(out)


def filler(n, p, s):
    if n <= len(s) or p == "":
        return ""
    k = n - len(s)
    return (p * k)[:k]


def last_index(p, s):
    found = [i for i in range(len(s) + 1) if s.startswith(p, i)]
    return found[-1] if found else -1


def lit(s):
    """s as a microFahr text in quotes"""
    out = []
    for ch in s:
        c = ord(ch)
        if ch in '"\\':
            out.append("\\" + ch)
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


SAMPLES = ["", "a", "ab", "abc", "héllo", "  hi  ", "\t\n x　", "ΣΑΣ", "ὈΔΥΣΣΕΎΣ", "aΣ", "Σa", "a.Σ", "ǅ", "ß", "ﬃ", "İstanbul", "ΐ",
           "aaa", "abab", "😀x😀", "x😀😀y", "  z﻿", "ǈǉ", "ŉ", "ᾈ", "ÁΣ́", "日本語"]
PIECES = ["", "a", "b", "ab", "é", "😀", "Σ", " "]


def cases(rng, count):
    """Each case: the call, as microFahr, and what it should give, as text or a number."""
    out = []
    for _ in range(count):
        s = rng.choice(SAMPLES) if rng.random() < 0.5 else "".join(rng.choice(PIECES + ["x", "ΣA", "\t"]) for _ in range(rng.randrange(6)))
        p = rng.choice(PIECES)
        t = rng.choice(PIECES)
        i = rng.randrange(-8, 9)
        j = rng.randrange(-8, 9)
        n = rng.randrange(0, 9)
        k = rng.choice([-1, 0, 1, 2, 3])
        a, b, c = lit(s), lit(p), lit(t)
        u = s.upper()
        lo = s.lower()
        out += [
            (f"str_upper({a}, tab, d)", u),
            (f"str_lower({a}, tab, d)", lo),
            (f"str_trim({a}, tab, 0, d)", s.strip(WHITE)),
            (f"str_trim({a}, tab, 1, d)", s.lstrip(WHITE)),
            (f"str_trim({a}, tab, 2, d)", s.rstrip(WHITE)),
            (f"str_slice({a}, {i}, {j}, d)", s[clip(i, len(s)):clip(j, len(s))]),
            (f"str_slice_from({a}, {i}, d)", s[clip(i, len(s)):]),
            (f"str_repeat({a}, {n}, d)", s * n),
            (f"str_pad({a}, {n}, {b}, d, true)", filler(n, p, s) + s),
            (f"str_pad({a}, {n}, {b}, d, false)", s + filler(n, p, s)),
            (f"str_swap({a}, {b}, {c}, {k}, d)", swap(s, p, t, lambda m: k < 0 or m == k)),
            (f"str_swap_last({a}, {b}, {c}, d)", swap(s, p, t, lambda m: m + 1 == len(scan(p, s)))),
            (f"str_count_of({a})", len(s)),
            (f"str_index_of({a}, {b})", (scan(p, s) or [-1])[0]),
            (f"str_last_index({a}, {b})", last_index(p, s)),
            (f"str_matches({a}, {b})", len(scan(p, s))),
            (f"str_starts({a}, {b})", int(s.startswith(p))),
            (f"str_ends({a}, {b})", int(s.endswith(p))),
            (f"str_compare({a}, {b})", (s > p) - (s < p)),
            (f"str_find({a}, {b})", s.encode().find(p.encode())),
            (f"join3({a}, {c}, {lit(lo)}, {b}, {min(k + 1, 3)}, d)", p.join([s, t, lo][:min(k + 1, 3)])),
        ]
        if s:
            q = rng.randrange(-len(s), len(s))
            out.append((f"str_at({a}, {q}, d)", s[q]))
    for v in [0, 7, -7, 10, -10, 9223372036854775807, -9223372036854775807, 123456789]:
        out.append((f"str_uint({abs(v)} as u64, {'true' if v < 0 else 'false'}, d)", str(v)))
    out.append(("str_uint(18446744073709551615 as u64, false, d)", "18446744073709551615"))
    out.append(("str_uint(9223372036854775808 as u64, true, d)", "-9223372036854775808"))
    for bits in (128, 256):
        for signed in (False, True):
            low = -(1 << bits - 1) if signed else 0
            for v in [0, 1, -1, 10, low, low + 1, (1 << bits - signed) - 1, rng.randrange(low, 1 << bits - signed), rng.randrange(low, 1 << bits - signed)]:
                if not low <= v < 1 << bits - signed:
                    continue
                u = v % (1 << bits)
                words = ", ".join(f"{u >> 64 * i & (1 << 64) - 1} as u64" for i in range(bits // 64))
                out.append((f"wide{bits // 64}({words}, {'true' if signed else 'false'}, d)", str(v)))
    return out


def test(count):
    rng = random.Random(1)
    tab = tab_values()
    all_cases = cases(rng, count)
    body = [f"    i64[{len(tab)}] tab = 0;"]
    body += [f"    tab[{i}] = {v};" for i, v in enumerate(tab)]
    body.append("    u8[512] d = 0;")
    for call, _ in all_cases:
        if isinstance(_, str):
            body.append(f"    show_text(d, {call});")
        elif call.startswith(("str_starts", "str_ends")):
            body.append(f"    if ({call}) {{ show_number(1); }} else {{ show_number(0); }}")
        else:
            body.append(f"    show_number({call});")
    src = (library() + """
i64 in 0..POS str_count_of(read u8[] a) { ret count_points(a); }

i64 in 0..POS wide2(u64 a, u64 b, bool minus, edit u8[] d) {
    u64[2] w = 0;
    w[0] = a;
    w[1] = b;
    ret str_wide(w, minus, d);
}

i64 in 0..POS wide4(u64 a, u64 b, u64 c, u64 e, bool minus, edit u8[] d) {
    u64[4] w = 0;
    w[0] = a;
    w[1] = b;
    w[2] = c;
    w[3] = e;
    ret str_wide(w, minus, d);
}

// x, y and z as join takes them, each in 40 bytes: its length word, and its bytes
i64 in 0..POS join3(read u8[] x, read u8[] y, read u8[] z, read u8[] p, i64 in 0..4 n, edit u8[] d) {
    u8[120] arr = 0;
    put_str(arr, 0, x);
    put_str(arr, 40, y);
    put_str(arr, 80, z);
    ret str_join(arr, n, 40, p, d);
}

void put_str(edit u8[120] arr, i64 in 0..81 at, read u8[] x) {
    i64 n = x.len;
    if (n in 0..256) { arr[at] = n as u8; }
    for (i64 i = 0; i < 32; i++) {
        if (i >= x.len) { break; }
        i64 j = at + 8 + i;
        if (j in 0..120) { arr[j] = x[i]; }
    }
}

host void print(read u8[] text) = 1;

// Each result is a line: a number, or a text's bytes in decimal.
void show_number(i64 in -2..POS v) {
    u8[24] out = 0;
    u64 m = 0;
    if (v >= 0) { m = v as u64; } else { m = 1; }
    i64 in 0..POS n = str_uint(m, v < 0, out);
    u8[1] end = 0;
    end[0] = '\\n';
    for (i64 i = 0; i < 24; i++) {
        if (i >= n) { break; }
        u8[1] one = 0;
        one[0] = out[i];
        print(one);
    }
    print(end);
}

void show_text(read u8[] d, i64 in 0..POS n) {
    for (i64 i = 0; i < d.len; i++) {
        if (i >= n) { break; }
        show_byte(d[i]);
    }
    u8[1] end = 0;
    end[0] = '\\n';
    print(end);
}

void show_byte(u8 b) {
    u8[4] out = 0;
    out[0] = ' ';
    out[1] = (48 + b / 100) as u8;
    out[2] = (48 + b / 10 % 10) as u8;
    out[3] = (48 + b % 10) as u8;
    print(out);
}

i64 main() {
""" + "\n".join(body) + "\n    ret 0;\n}\n")
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "t.mfahr")
        open(path, "w", encoding="utf8").write(src)
        r = subprocess.run([MFC, path, "-o", os.path.join(tmp, "t")], capture_output=True, text=True)
        if r.returncode:
            sys.exit("make: the test does not compile:\n" + r.stdout + r.stderr)
        r = subprocess.run([os.path.join(tmp, "t")], capture_output=True)
    lines = r.stdout.decode().split("\n")
    bad = 0
    for (call, want), line in zip(all_cases, lines):
        if isinstance(want, str):
            got = bytes(int(x) for x in line.split()).decode("utf8", "replace")
        else:
            got = int(line) if line.strip() else None
        if got != want:
            bad += 1
            if bad <= 20:
                print(f"make: {call} gave {got!r}, and should give {want!r}")
    if len(lines) < len(all_cases):
        print(f"make: only {len(lines)} of {len(all_cases)} results", r.stderr.decode()[-500:])
        bad += 1
    print(f"make: {len(all_cases)} calls, {bad} wrong")
    return bad == 0


# ---- frc/strcode.mfahr ----

# The routines frc calls, with the name frc has for each
PUBLIC = ["count_points", "str_index_of", "str_last_index", "str_starts", "str_ends", "str_matches", "str_compare", "str_copy", "str_slice",
          "str_slice_from", "str_at", "str_repeat", "str_pad", "str_swap", "str_swap_last", "str_upper", "str_lower", "str_trim", "str_uint",
          "decode_at", "width_at", "str_wide", "str_find", "str_join"]


def segments(asm):
    """The compiled code as pieces: each function, and each routine of mfc's own that is called. Gives {label: (name, lines)} and the order."""
    lines = asm.split("\n")
    start = next(i for i, l in enumerate(lines) if re.match(r"F\d+:", l))
    called = set(re.findall(r"jal r15, (L\d+)", asm))
    pieces, order, current = {}, [], None
    for line in lines[start:]:
        m = re.match(r"(F\d+): ; (\w+)", line)
        h = re.match(r"(L\d+):$", line)
        if m or (h and h.group(1) in called):
            label = (m or h).group(1)
            current = label
            pieces[label] = (m.group(2) if m else label, [])
            order.append(label)
        if current and line.strip():
            pieces[current][1].append(line)
    return pieces, order


def mfahr_text(text):
    """text as a Fahr text in quotes"""
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t") + '"'


def write():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "str.s")
        subprocess.run([MFC, LIB, "-S", "-o", path], check=True)
        asm = open(path, encoding="utf8").read()
    pieces, order = segments(asm)
    names = {name: label for label, (name, _) in pieces.items()}
    order = [l for l in order if pieces[l][0] != "main"]
    index = {l: i for i, l in enumerate(order)}

    def own(text):
        return re.sub(r"\b([FL]\d+)\b", r"X\1", text)

    def needs(label):
        seen, todo = set(), [label]
        while todo:
            x = todo.pop()
            if x in seen:
                continue
            seen.add(x)
            todo += re.findall(r"jal r15, ([FL]\d+)", "\n".join(pieces[x][1]))
        return sorted(index[x] for x in seen)

    out = ["// Written by lib/make.py from lib/str.mfahr, which mfc compiles: do not change it by hand.",
           "//",
           "// The routines that code for str calls, as nanoFahr assembly with labels that start with X, and the Unicode tables they are given.",
           ""]
    for i, name in enumerate(PUBLIC):
        out.append(f"@SR_{name.upper().removeprefix('STR_')} ({i})")
    # The most stack any routine takes, with those it calls
    def frame(label):
        m = re.match(r"\s+li r12, (\d+)", pieces[label][1][1]) if len(pieces[label][1]) > 2 and "sub r14, r14, r12" in pieces[label][1][2] else None
        return int(m.group(1)) if m else 0
    deepest = {}

    def stack(label):
        if label not in deepest:
            deepest[label] = 0
            calls = re.findall(r"jal r15, ([FL]\d+)", "\n".join(pieces[label][1]))
            deepest[label] = frame(label) + max([stack(c) for c in calls], default=0)
        return deepest[label]
    most = max(stack(names[n]) for n in PUBLIC)
    out += [f"@SR_COUNT_ALL ({len(PUBLIC)})", f"@SR_PIECES ({len(order)})", f"@TAB_WORDS ({len(tab_values())})",
            f"@SR_STACK ({most})        // the most stack a routine takes", ""]
    out.append("// The label of routine r")
    out.append("void say_routine(i64 in 0..SR_COUNT_ALL r) {")
    for name in PUBLIC:
        out.append(f"    if (r == SR_{name.upper().removeprefix('STR_')}) {{ say(\"X{names[name]}\"); }}")
    out += ["}", ""]
    out.append("// Writes the routines in wanted, and those they call.")
    out.append("void say_routines(read bool[32] wanted) {")
    out.append("    bool[SR_PIECES] piece = 0;")
    for name in PUBLIC:
        sets = " ".join(f"piece[{k}] = true;" for k in needs(names[name]))
        out.append(f"    if (wanted[SR_{name.upper().removeprefix('STR_')}]) {{ {sets} }}")
    for i, label in enumerate(order):
        out.append(f"    if (piece[{i}]) {{")
        body = [own(l) for l in pieces[label][1]]
        for k in range(0, len(body), 60):
            out.append(f"        say({mfahr_text(chr(10).join(body[k:k + 60]) + chr(10))});")
        out.append("    }")
    out += ["}", ""]
    out.append("// The Unicode tables, as numbers in memory")
    out.append("void say_tab() {")
    words = [str(v % (1 << 64)) for v in tab_values()]
    for k in range(0, len(words), 64):
        out.append(f"    say({mfahr_text(''.join('    .quad ' + w + chr(10) for w in words[k:k + 64]))});")
    out += ["}", ""]
    text = "\n".join(out)
    if "--check" in sys.argv:
        if open(OUT, encoding="utf8").read() != text:
            sys.exit("make: frc/strcode.mfahr is not up to date: run python3 frc/lib/make.py")
        print("make: up to date")
        return
    open(OUT, "w", encoding="utf8").write(text)
    print(f"make: {len(order)} pieces, {len(text)} bytes")


def main():
    if "--test" in sys.argv:
        sys.exit(0 if test(int(os.environ.get("COUNT", "60"))) else 1)
    write()


if __name__ == "__main__":
    main()

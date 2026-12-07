#!/usr/bin/env python3
"""Writes hol/fahrUnicodeScript.sml: the Unicode tables that str's upper(), lower() and trims use, from the Unicode data in Python's unicodedata.

usage: unicode.py [--check]    --check writes nothing, and fails if the file is not up to date.

A case mapping is as JavaScript's toUpperCase and toLowerCase have it: the full mappings, with none that depends on a language. lower() also has
the final sigma rule, which needs to know which characters are cased and which are ignored next to them. Python's own str.upper() and str.lower()
are the same mappings, and are what the tables are read from.
"""
import os
import sys
import unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "fahrUnicodeScript.sml")
TOP = 0x110000


def chars():
    return (c for c in range(TOP) if not 0xD800 <= c < 0xE000)


def runs(pairs):
    """(c, d) with d = c + k, as (from, to, step, k): every step-th number from from up to to maps to itself plus k."""
    out = []    # [first, last, step, k]
    for c, d in pairs:
        k = d - c
        if out and out[-1][3] == k:
            r = out[-1]
            if r[0] == r[1] and c - r[0] in (1, 2):
                r[1], r[2] = c, c - r[0]
                continue
            if r[0] != r[1] and c == r[1] + r[2]:
                r[1] = c
                continue
        out.append([c, c, 1, k])
    done = [(a, last + 1, step, k) for a, last, step, k in out]
    assert sorted((c, c + k) for a, b, step, k in done for c in range(a, b, step)) == sorted(pairs)
    return done


def mapping(f):
    """The characters f changes: those to one character as runs, and the others as a list."""
    single, multi = [], []
    for c in chars():
        m = f(chr(c))
        if m == chr(c):
            continue
        if len(m) == 1:
            single.append((c, ord(m)))
        else:
            multi.append((c, [ord(x) for x in m]))
    return runs(single), multi


def ranges(test):
    out = []
    for c in range(TOP):
        if 0xD800 <= c < 0xE000 or not test(chr(c)):
            continue
        if out and out[-1][1] == c:
            out[-1][1] = c + 1
        else:
            out.append([c, c + 1])
    return out


def cased(x):
    # Python's lower() turns a capital sigma after a cased character, with nothing cased after it, into the final one.
    return (x + "Σ").lower()[-1] == "ς"


def ignorable(x):
    return not cased(x) and ("A" + x + "Σ").lower()[-1] == "ς"


# JavaScript's white space and line ends: what trim() takes away.
def white(x):
    return x in "\t\n\v\f\r  ﻿  " or unicodedata.category(x) == "Zs"


def hol_runs(rs):
    return "[" + "; ".join(f"({a}, {b}, {s}, {k})" for a, b, s, k in rs) + "]"


def hol_multi(ms):
    return "[" + "; ".join(f"({c}, [{'; '.join(map(str, m))}])" for c, m in ms) + "]"


def hol_ranges(rs):
    return "[" + "; ".join(f"({a}, {b})" for a, b in rs) + "]"


def lines(text, width=150):
    """Breaks a long list after its separators."""
    out, line = [], "  "
    for piece in text.split("; "):
        if len(line) + len(piece) > width:
            out.append(line.rstrip())
            line = "    "
        line += piece + "; "
    out.append(line[:-2])
    return "\n".join(out)


def write():
    up_runs, up_multi = mapping(str.upper)
    low_runs, low_multi = mapping(str.lower)
    parts = [
        f"(* Written by unicode.py from Unicode {unicodedata.unidata_version}: do not change it by hand.\n\n"
        "   A run (a, b, s, k) maps every s-th code point from a up to b to itself plus k. *)",
        "Theory fahrUnicode\nAncestors\n  integer list\nLibs\n  intLib",
        f"Definition upper_runs_def:\n  upper_runs : (num # num # num # int) list =\n{lines(hol_runs(up_runs))}\nEnd",
        f"Definition upper_more_def:\n  upper_more : (num # num list) list =\n{lines(hol_multi(up_multi))}\nEnd",
        f"Definition lower_runs_def:\n  lower_runs : (num # num # num # int) list =\n{lines(hol_runs(low_runs))}\nEnd",
        f"Definition lower_more_def:\n  lower_more : (num # num list) list =\n{lines(hol_multi(low_multi))}\nEnd",
        f"Definition cased_ranges_def:\n  cased_ranges : (num # num) list =\n{lines(hol_ranges(ranges(cased)))}\nEnd",
        f"Definition ignorable_ranges_def:\n  ignorable_ranges : (num # num) list =\n{lines(hol_ranges(ranges(ignorable)))}\nEnd",
        f"Definition white_ranges_def:\n  white_ranges : (num # num) list =\n{lines(hol_ranges(ranges(white)))}\nEnd",
    ]
    return "\n\n".join(parts) + "\n"


def tables():
    """The same tables, for frc: each as a flat list of numbers."""
    up_runs, up_multi = mapping(str.upper)
    low_runs, low_multi = mapping(str.lower)
    return {"upper_runs": up_runs, "upper_more": up_multi, "lower_runs": low_runs, "lower_more": low_multi,
            "cased": ranges(cased), "ignorable": ranges(ignorable), "white": ranges(white)}


def main():
    text = write()
    if "--check" in sys.argv:
        with open(OUT, encoding="utf8") as f:
            if f.read() != text:
                sys.exit("unicode: hol/fahrUnicodeScript.sml is not up to date: run python3 hol/unicode.py")
        print("unicode: up to date")
        return
    with open(OUT, "w", encoding="utf8") as f:
        f.write(text)
    t = tables()
    print(f"unicode: Unicode {unicodedata.unidata_version}, " + ", ".join(f"{len(v)} {k}" for k, v in t.items()))


if __name__ == "__main__":
    main()

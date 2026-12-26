#!/usr/bin/env python3
"""Tests `frc repl`, the interactive session. It feeds scripted lines on standard input and checks what the
REPL prints on standard output (the values it shows and the output a program makes) and that errors neither
stop it nor corrupt what it has kept.

The REPL keeps the session as source and recompiles it on each entry, so this exercises the whole launcher
path (read to classify, build to run), not frc alone. Values and program output go to standard output;
prompts, :list, and errors go to standard error.

usage: check_repl.py
Builds frc with mfc (MFC says where), and needs microFahr's nfas and mfrun (MFAHR says where).
"""
import os
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(ROOT, "tests"))
import check_frc

FRC = os.path.join(ROOT, "frc", "frc")
LIMIT = 300


def session(lines):
    """Run `frc repl` with these entries on standard input. Returns (stdout, stderr)."""
    text = "".join(line + "\n" for line in lines)
    r = subprocess.run([FRC, "repl"], input=text.encode(), capture_output=True, timeout=LIMIT)
    return r.stdout.decode(errors="replace"), r.stderr.decode(errors="replace")


bad = []


def expect(name, lines, want_out, *, out_has=(), err_has=(), err_lacks=()):
    out, err = session(lines)
    if want_out is not None and out != want_out:
        bad.append(f"{name}: standard output was {out!r}, expected {want_out!r} (stderr {err!r})")
    for s in out_has:
        if s not in out:
            bad.append(f"{name}: standard output {out!r} is missing {s!r}")
    for s in err_has:
        if s not in err:
            bad.append(f"{name}: standard error {err!r} is missing {s!r}")
    for s in err_lacks:
        if s in err:
            bad.append(f"{name}: standard error {err!r} should not have {s!r}")


def main():
    check_frc.build()

    # A binding persists, and a later expression over it is shown. Integers and bools.
    expect("bindings and values",
           ["panic i64 x = 21;", "x + x", "x == 21", "x > 100"],
           "42\ntrue\nfalse\n")

    # A function is kept and called.
    expect("function then call",
           ["ngc panic i64 dbl(panic i64 n) { ret n + n; }", "dbl(20)"],
           "40\n")

    # Statements print, and only the new output is shown each time (the replayed prefix is stripped).
    expect("output delta",
           ["panic u8[2] s = 0;", "s[0] = 'A'; s[1] = 10;", "print(s);",
            "s[0] = 'B';", "print(s);"],
           "A\nB\n")

    # Sign and size of a shown value.
    expect("negative and large",
           ["0 - 42", "1000000000", "123456789012345"],
           "-42\n1000000000\n123456789012345\n")

    # The value 0.
    expect("zero", ["0"], "0\n")

    # A redefinition is refused, and the first definition still stands.
    expect("redefinition refused",
           ["ngc panic i64 f(panic i64 n){ ret n + 1; }",
            "ngc panic i64 f(panic i64 n){ ret n + 2; }",
            "f(10)"],
           "11\n", err_has=["already taken"])

    # An error does not stop the REPL or corrupt the kept state.
    expect("error recovery",
           ["panic i64 a = 5;", "nope", "a + a"],
           "10\n", err_has=["not declared"])

    # print (capability 1) is already provided; a user's own cap-1 host is skipped, not a fatal clash.
    expect("print provided",
           ["host void print(read panic u8[] text) = 1;",
            "panic u8[1] c = 0;", "c[0] = '!';", "print(c);"],
           "!", err_has=["already available"])

    # main is the REPL's.
    expect("main rejected",
           ["ngc panic i64 main() { ret 7; }"],
           "", err_has=["main is the REPL's"])

    # :drop forgets the last statement; :reset forgets everything.
    expect("drop",
           ["panic u8[1] c = 0;", "c[0] = 'X';", "print(c);", ":drop", "c[0] = 'Y';", "print(c);"],
           "XY")
    expect("reset",
           ["panic i64 x = 1;", ":reset", "x"],
           "", err_has=["not declared"])

    # A capability other than 1 or 2 is not offered in v1.
    expect("io only",
           ['host void win(panic i64 w, panic i64 h) = 3;'],
           "", err_has=["output only"])

    # :type says how an expression would be shown.
    expect("type int", ["7 + 1", ":type 7 + 1"], "8\n", err_has=["int"])
    expect("type bool", [":type 1 == 1"], None, err_has=["bool"])
    expect("type neither", [":type \"hi\""], None, err_has=["neither"])

    if bad:
        sys.exit("\n".join(bad))
    print(f"frc repl: {14} scripted sessions, each with the output it should have.")


if __name__ == "__main__":
    main()

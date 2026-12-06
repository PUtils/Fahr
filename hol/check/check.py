#!/usr/bin/env python3
"""Checks one build: compiles FILE with frc and microFahr's nfas, then has HOL4 evaluate wfile on the bytecode they make and the program it read.

    check.py FILE.fahr [--express each|end] [--fuel N] [--nfb BYTECODE]

--nfb checks that bytecode against FILE instead of the one frc and nfas make, for testing that a wrong one is refused.

It prints "checked" and exits 0 when wfile is true, so fahrFileTheory.file_ok holds for that file. Anything else is a failure: the check
covers a main that calls nothing, with no globals, arrays or host calls, and says so when a program is outside that.
Needs HOLDIR, and the theories in this folder built. HOL runs through proof-tools/hol-one.sh when it is there."""
import os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
FAHR = os.path.abspath(os.path.join(HERE, "..", ".."))
FRC = os.path.join(FAHR, "frc", "frc")
MFAHR = os.environ.get("MFAHR", os.path.join(FAHR, "..", "microFahr", "build"))
HOL_ONE = os.path.expanduser("~/CLionProjects/proof-tools/hol-one.sh")


def frc(*args):
    r = subprocess.run([FRC, *args], capture_output=True, text=True, cwd=FAHR)
    if r.returncode != 0:
        sys.exit("frc %s failed:\n%s%s" % (args[0], r.stdout, r.stderr))
    return r.stdout


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    src = os.path.abspath(args[0])
    express = "Each"
    fuel = 300
    given = None
    i = 1
    while i < len(args):
        if args[i] == "--express":
            express = {"each": "Each", "end": "End"}[args[i + 1]]
            i += 2
        elif args[i] == "--nfb":
            given = os.path.abspath(args[i + 1])
            i += 2
        elif args[i] == "--fuel":
            fuel = int(args[i + 1])
            i += 2
        else:
            sys.exit("unknown option " + args[i])

    with tempfile.TemporaryDirectory() as tmp:
        # The bytecode a build puts after the runner: frc's assembly, put together by microFahr's nfas.
        asm = os.path.join(tmp, "a.nfahr")
        nfb = os.path.join(tmp, "a.nfb")
        with open(asm, "w") as out:
            out.write(frc("asm", src))
        r = subprocess.run([os.path.join(MFAHR, "nfas"), asm, "-o", nfb], capture_output=True, text=True)
        if r.returncode != 0:
            sys.exit("nfas failed:\n" + r.stdout + r.stderr)
        data = open(given or nfb, "rb").read()
        hol = frc("hol", src)

        g = re.search(r"val globals = ``(.*?)``;", hol, re.S)
        fs = re.findall(r'\("([^"]*)", ``(.*?)``\)', hol, re.S)
        if not g or not fs:
            sys.exit("could not read frc hol's output")
        funcs = "; ".join('("%s", %s)' % (name, term) for name, term in fs)
        bytes_term = "[" + "; ".join("%dw" % b for b in data) + "] : word8 list"

        script = os.path.join(tmp, "check.sml")
        with open(script, "w") as out:
            out.write('''load "fahrFileTheory"; load "wordsLib"; load "intLib"; load "integer_wordLib";
open fahrFileTheory fahrProgTheory fahrCheckTheory fahrWalkTheory fahrFsymTheory fahrMachTheory fahrSymTheory machineTheory fileTheory fahrTheory fahrIntTheory;
Overload ty = ``\\m t. <| mode := SOME m ; ity := t ; range := NONE |>``;
Overload rg = ``\\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``;
Overload block = ``\\l. FOLDR Seq Skip l``;
val file = ``%s``;
val P = ``<| decls := %s ; funcs := [%s] ; host := ARB |> : unit program``;
val ex_eq = Q.prove (`!x:'z. $? ($= x)`, gen_tac >> CONV_TAC (RAND_CONV (REWR_CONV (GSYM ETA_AX))) >> BETA_TAC >> qexists_tac `x` >> REFL_TAC);
val th = CONV_RULE (RHS_CONV (SIMP_CONV (srw_ss()) [ex_eq] THENC EVAL)) (EVAL ``wfile ^file ^P %s %d``);
val _ = print (if aconv (rhs (concl th)) T then "RESULT T\\n" else "RESULT " ^ term_to_string (rhs (concl th)) ^ "\\n");
''' % (bytes_term, g.group(1), funcs, express, fuel))

        holdir = os.environ.get("HOLDIR", os.path.expanduser("~/CLionProjects/proof-tools/pinned/HOL"))
        cmd = [os.path.join(holdir, "bin", "hol"), "--maxheap", "4000M"]
        if os.path.exists(HOL_ONE):
            cmd = [HOL_ONE] + cmd
        r = subprocess.run(cmd, stdin=open(script), capture_output=True, text=True, cwd=HERE)
        m = re.search(r"^RESULT (.*)$", r.stdout, re.M)
        if m and m.group(1) == "T":
            print("checked")
            return
        sys.exit("not checked: %s" % (m.group(1) if m else (r.stdout[-2000:] + r.stderr[-2000:])))


if __name__ == "__main__":
    main()

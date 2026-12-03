#!/usr/bin/env python3
"""Writes hol/fahrProgramsScript.sml: programs in the form frc prints them in, each run by the definition, with what it has to give.

usage: programs.py [--check]    --check writes nothing, and fails if the file is not up to date

Life, the fire and tests/shared.fahr use only what microFahr has too, so what they have to give comes from microFahr's compiler, run on the same source with
Fahr's words taken out. MFC is where mfc is, and otherwise it is looked for next to this repository.
"""
import os
import re
import subprocess
import sys
import tempfile
import textwrap

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tests"))
import check_frc

HEAD = r'''(* Written by programs.py. Not to be changed by hand.

   Programs run by the definition. Each is Fahr source, printed by frc in the definition's form, so these examples test frc's checker as well as the definition. What Life,
   the fire and shared.fahr have to give is what microFahr's compiler makes of the same source. *)
Theory fahrPrograms
Ancestors
  fahr fahrInt integer alist list
Libs
  intLib

Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``
Overload rg[local] = ``\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``
Overload block[local] = ``\l. FOLDR Seq Skip l``
'''

FUNS = r'''
val count = ref 0;

(* Gives a name to each function, with its blocks already written out, so that running it does not repeat that. *)
fun define name (f, tm) =
  let val _ = count := !count + 1
      val v = mk_var (name ^ "_" ^ Int.toString (!count), type_of tm)
      val th = new_definition (name ^ "_" ^ Int.toString (!count) ^ "_def", mk_eq (v, rhs (concl (EVAL tm))))
  in computeLib.add_funs [th]; pairSyntax.mk_pair (stringSyntax.fromMLstring f, lhs (concl th)) end;

fun program name globals functions host =
  let val funcs = listSyntax.mk_list (map (define name) functions, ``:string # func``)
      val _ = count := 0
      val tm = ``<| decls := ^globals ; funcs := ^funcs ; host := ^host |>``
      val th = new_definition (name ^ "_def", mk_eq (mk_var (name, type_of tm), tm))
  in computeLib.add_funs [th] end;

fun example name tm =
  let val clock = Timer.startRealTimer ()
      val th = EVAL tm
      val _ = print ("example " ^ name ^ " " ^ Time.toString (Timer.checkRealTimer clock) ^ " s\n")
  in if aconv (rhs (concl th)) T then save_thm (name, EQT_ELIM th)
     else (print ("example " ^ name ^ " failed: it gives\n" ^ thm_to_string th ^ "\n"); raise Fail name)
  end;

(* main's result, and the host's world. *)
Definition outcome_def:
  outcome r = case r of Ended s Next => SOME (ALOOKUP s.vars "", s.world) | _ => NONE
End

(* A host with print, which keeps what was printed, the last of it first. *)
Definition print_host_def:
  print_host (w : int list) (cap : int) (sent : int list list) (room : num list) = (REVERSE (HD sent) ++ w, 0 : int, [] : int list list)
End

(* The fire's host. Its world is how many times it can be asked for an event before the window is closed, and the frames shown, the last one first. *)
Definition fire_host_def:
  fire_host w cap (sent : int list list) (room : num list) =
    if cap = 4 then ((FST w, HD sent::SND w), 0, [])
    else if cap = 5 then (if FST w = 0 then (w, 1, [[1; 0; 0; 0]]) else ((FST w - 1, SND w), 0, []))
    else (w, 0, []) : (num # int list list) # int # int list list
End
'''


def in_hol(name, src):
    status, out = check_frc.run("hol", name + ".fahr", src)
    if status:
        sys.exit(f"frc refuses {name}: {out}")
    return out


def by_microfahr(src):
    """What microFahr's compiler makes of the same source: the exit code, and what is printed."""
    src = re.sub(r"(?m)^\s*(invariant|decreases|requires|ensures)\b.*$", "", src)
    src = re.sub(r"\b(ngc|panic|unbound)\s+", "", src)
    src = re.sub(r"0x[0-9A-Fa-f_]+", lambda m: m[0].replace("_", ""), src)
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "a.mfahr")
        with open(path, "w", encoding="utf8") as f:
            f.write(src)
        subprocess.run([check_frc.MFC, path, "-o", os.path.join(d, "a")], check=True)
        r = subprocess.run([os.path.join(d, "a")], capture_output=True, check=False)
    return r.returncode, r.stdout


def numbers(data):
    return "[" + "\n   ".join(textwrap.wrap("; ".join(map(str, data)), 150)) + "]"


def part(name, text, note, host):
    return f"\n(* ---- {note} ---- *)\n\n{text}\nval _ = program \"{name}\" globals functions ``{host}``;\n"


def main():
    check_frc.build()
    src = {}
    for name in ("examples/life", "examples/fire", "examples/sum_to", "tests/shared", "tests/own"):
        with open(os.path.join(ROOT, name + ".fahr"), encoding="utf8") as f:
            src[os.path.basename(name)] = f.read()
    out = HEAD + FUNS

    for name, note in (("shared", "tests/shared.fahr"), ("life", "Life, on its own board of 8 rows of 16")):
        code, printed = by_microfahr(src[name])
        out += part(name, in_hol(name, src[name]), note, "print_host")
        out += f'val _ = example "{name}_runs"\n  ``outcome (start 600 Each {name} []) = SOME (SOME (Num {code}), REVERSE\n  {numbers(printed)})``;\n'

    # The fire in a window of 4 by 8. For microFahr, the window's calls become functions that print a frame, and close it after three.
    small = src["fire"].replace("@WIDTH (320)", "@WIDTH (4)").replace("@HEIGHT (200)", "@HEIGHT (8)")
    plain = re.sub(r"\nhost .*", "", small)
    plain = plain.replace("global {", "host void print(read u8[] text) = 1;\nglobal {\n    i64 polls;\n", 1)
    plain = plain.replace("ngc panic i64 main()", "void window_show(read u8[HEIGHT * WIDTH * 4] f) { print(f); }\ni64 window_open(i64 w, i64 h) { ret 0; }\n"
                          "i64 poll_event(edit Event e) { polls++; i64 p = polls else { ret 0; }; if (p == 4) { e.kind = 1; ret 1; } ret 0; }\ni64 main()", 1)
    code, printed = by_microfahr(plain)
    frames = [printed[k:k + 128] for k in range(0, len(printed), 128)]
    assert len(frames) == 3 and len(printed) == 384
    out += part("fire", in_hol("fire", small), "The fire, in a window of 4 by 8", "fire_host")
    out += f'val _ = example "fire_runs"\n  ``outcome (start 900 Each fire (3, [])) = SOME (SOME (Num {code}), (0, REVERSE\n  [{("; " + chr(10) + "   ").join(map(numbers, frames))}]))``;\n'

    out += part("sum_to", in_hol("sum_to", src["sum_to"]), "examples/sum_to.fahr", "print_host")
    out += f'val _ = example "sum_to_runs" ``outcome (start 600 Each sum_to []) = SOME (SOME (Num {by_microfahr(src["sum_to"])[0]}), [])``;\n'

    out += part("own", in_hol("own", src["own"]), "tests/own.fahr, which checks itself", "print_host")
    out += 'val _ = example "own_runs" ``outcome (start 600 Each own []) = SOME (SOME (Num 0), [])``;\n'

    path = os.path.join(ROOT, "hol", "fahrProgramsScript.sml")
    if "--check" in sys.argv:
        with open(path, encoding="utf8") as f:
            if f.read() != out:
                sys.exit("hol/fahrProgramsScript.sml is not up to date: run python3 hol/programs.py, and build it")
        print("programs: hol/fahrProgramsScript.sml is what frc prints")
        return
    with open(path, "w", encoding="utf8") as f:
        f.write(out)
    print(f"programs: {out.count('val _ = example')} in hol/fahrProgramsScript.sml")


if __name__ == "__main__":
    main()

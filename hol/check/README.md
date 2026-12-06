<h1><img src="../../docs/logo/fahr-mark.svg" alt="" height="32"> Checking what frc compiles</h1>

**Status: begun, 2026-12-06.** frc is not proved. Instead, each build can be checked: a checker written in HOL4, and proved once to be
sound, is run on the bytecode frc and microFahr's `nfas` make and on the program frc read. When it says yes, the theorem `file_ok` holds for
that file: run on [nanoFahr's machine](https://github.com/PUtils/nanoFahr/tree/main/hol), the file halts with the number
[the definition](../README.md) gives for the program.

```bash
python3 check.py FILE.fahr          # prints "checked", or "not checked"
python3 ../../tests/check_built.py  # small programs are checked, and changed bytecode is refused
```

It takes about fifteen seconds for a small program. The code is read back from the file's own bytes, as the machine decodes them, so
nothing between frc's output and the machine is trusted.

| Theory | What it has |
|---|---|
| [`fahrSym`](fahrSymScript.sml) | Numbers worked out without knowing them: sums of atoms, and what is known about the atoms |
| [`fahrFsym`](fahrFsymScript.sml) | Fahr's expressions worked out on such sums, as the definition works them out on numbers |
| [`fahrMach`](fahrMachScript.sml) | nanoFahr's machine run on sums instead of words, for straight-line code |
| [`fahrWalk`](fahrWalkScript.sml) | A function's statements and its code followed together, through ifs, loops, `break`, `continue` and `ret` |
| [`fahrCheck`](fahrCheckScript.sml) | A whole function, from the call to its return |
| [`fahrProg`](fahrProgScript.sml) | A whole program: both ways frc starts one, with and without `underentry` |
| [`fahrFile`](fahrFileScript.sml) | The file: its header, its code and its constants, as nanoFahr's loader reads them |

## Proved

| Theorem | What it says |
|---|---|
| `wstmt_ok` | A statement whose walk succeeds is followed by the code: every run of the statement is matched by a run of the machine |
| `fun_ok` | A function that passes reaches its return with the value the definition gives, and the registers it has to keep |
| `prog_ok`, `prog_ok_plain` | A program that passes halts with what `main` gives back |
| `file_ok` | A file that passes, and that nanoFahr's loader accepts, halts with what `main` gives back |

## Not covered yet

The check refuses what it does not cover: calls, globals, arrays, structs, host calls, and the `modulo` and `clamp` modes. A program outside
that is said not to be checked, never checked wrongly.

## Building

```bash
export HOLDIR=path/to/HOL      # as in ../README.md
cd hol/check && $HOLDIR/bin/Holmake fahrFileTheory
```

It needs nanoFahr next to this repository, or where `NANOFAHR` says in the Holmakefile.

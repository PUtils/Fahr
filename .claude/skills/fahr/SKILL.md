---
name: fahr
description: Install, build, write, check, test and prove Fahr programs with frc, the Fahr compiler (PUtils/Fahr, nanoFahr, microFahr). Use whenever a task involves Fahr or .fahr/.ifahr/.mfahr files, frc commands (build, check, prove, test, fmt, doc, repl, bind, verify), fahr.config, the nanoFahr VM or its HOL4 proofs, or setting up a Fahr toolchain on a machine.
---

# Fahr

Fahr is a systems language family built so that a bug in a program or in its compiler can produce a wrong program, but never a sandbox escape.

## The three repositories

Clone all three side by side in one folder. Then no environment variable is needed.

| Repo | What it is | Language |
|---|---|---|
| `github.com/PUtils/Fahr` | The language and `frc`, its reference compiler | Fahr, with frc written in microFahr |
| `github.com/PUtils/nanoFahr` | The bytecode VM, its proofs in HOL4/Pancake, and the native backends (Arm64, x86-64, RV, MIPS, PPC, Thumb, Wasm) | HOL4, Pancake, C |
| `github.com/PUtils/microFahr` | `mfc`, a small language that compiles to nanoFahr; also `nfas`, the assembler, and `mfrun`, the runner | C |

- **The pipeline:** a `.fahr` file goes through frc, which emits nanoFahr bytecode (`.nfb`). It then runs either in the proved VM (`mfrun`) or through a proved native translator (`nftr`).
- **frc runs in the sandbox too:** frc is a microFahr program that runs inside the sandbox itself.
- **Status:** all three are work in progress. The syntax and stdlib still change, so check the repo docs rather than memory.

## Install

```bash
mkdir -p ~/src/fahr && cd ~/src/fahr
git clone https://github.com/PUtils/Fahr && git clone https://github.com/PUtils/nanoFahr && git clone https://github.com/PUtils/microFahr
cd microFahr && make CCOMP=clang      # CompCert (ccomp) is the default; clang works. Needs a static raylib (RAYLIB=/opt/homebrew)
cd ../Fahr && python3 tests/check_frc.py   # builds build/frc, then tests it (~6 min)
sh frc/install.sh                     # links frc into ~/.local/bin; prints which variables are missing
frc version                           # versions of frc, nanoFahr, microFahr, backends
```

`frc update` fast-forwards all three repos, where that is safe, and rebuilds whatever moved.

**Environment variables**, needed only when the repos are not side by side:

| Variable | Points to | Needed for |
|---|---|---|
| `MFAHR` | microFahr's `build/`, which holds `nfas` and `mfrun` | everything |
| `MFC` | `microFahr/build/mfc` | building frc |
| `NANOFAHR` | the nanoFahr checkout | `frc version`, tests |
| `HOLDIR` | the HOL4 install | `frc prove` |
| `CAKEMLDIR` | the CakeML install | only for `frc version` to show it |

For the test suites, set all three explicitly: `MFC=…/microFahr/build/mfc MFAHR=…/microFahr/build NANOFAHR=…/nanoFahr`.

## Everyday commands

```bash
frc build a.fahr [-o out] [-g]   # program; -g writes out.nfdbg for the debugger
frc check a.fahr | frc check     # names, types, proofs (file or whole project); silent when right
frc prove a.fahr                 # HOL4 proves contracts and "never goes wrong"; cached in a.fahr.proved
frc test x_test.fahr [--coverage]  # runs functions named test_*
frc fmt a.fahr [--write]         # one canonical format; exit 1 if unformatted
frc fix a.fahr [--write|--all]   # suggested fix for the first error
frc explain F0042                # what an error code means
frc asm | tree | hol | read a.fahr   # nanoFahr assembly, syntax tree, HOL4 definition, parsed source
frc doc a.fahr                   # Markdown API reference
frc repl                         # interactive
frc bind ...                     # typed bindings to call Fahr from C and other languages
frc verify / frc trust           # package signatures (registry)
```

The man page is `man ./frc/frc.1`, and `frc/README.md` covers everything.

## Writing Fahr

These two files are the minimum to read before writing Fahr:
- `docs/getting-started.md`;
- `docs/reference/README.md`, which has one page per keyword, type, operator and host call.

The full grammar is in `docs/grammar.md`, and the design rationale is in `docs/design.md`. A typical function:

```fahr
ngc panic i64 sum_to(i64 in 0..1000000 n) {
    panic i64 total = 0;
    i64 in 0..1000000 i = 0;
    while (i < n)
        invariant 0 <= i and i <= n
        invariant 2 * total == i * (i + 1)
        decreases n - i
    { i = i + 1; total = total + i; }
    ret total;
}
ngc panic i64 main() { panic i64 s = sum_to(10) else { ret -1; }; ret s; }
```

Things that differ from C or Rust:
- **Range types.** `i64 in 0..10` carries a fact that frc uses. In-range array accesses are proved in bounds and compiled with no check.
- **`ngc` / `gc`** is the function's memory node (no collector, or garbage-collected).
- **`panic`** marks a value or function that may fail. A caller handles the failure with `else { … }`.
- **Contracts.** Loops carry `invariant` and `decreases` clauses, and `frc prove` checks them in HOL4.
- **`ret`, not `return`.** Statements end with `;`.
- **Capabilities.** Programs reach the outside world only through numbered host capabilities, which are granted by the runner. There is no ambient I/O.
- **`fahr.config`** holds project settings. Separate compilation uses `.ifahr` interface files, and `frc sigs` prints their signature tables.

Never invent syntax. When unsure, grep `docs/reference/` and `tests/*.fahr` for a real example, and run `frc check` on every change.

## Tests (Fahr repo)

- `python3 tests/check_frc.py` builds frc and runs most checks.
- `python3 tests/check_reference.py` builds and runs every docs example.
- There are other `tests/check_*.py` suites: host, test, doc, update, version, bind, grammar, crypt, fmt, repl.
- `check_code.py` needs Python 3.10 or later (`/opt/homebrew/bin/python3.15` on macOS, where the default python3 is 3.9).
- `check_built` and `check_prove` need HOL4 and are slow.
- If you touch `docs/grammar.md`, regenerate the tables and run `python3 frc/tables.py --check`.
- macOS has no `timeout` command. Don't wrap commands in it.

## nanoFahr proofs (HOL4)

- **Theories:** they live in `hol/**`, as `*Script.sml` files.
- **Building:** build with Holmake using explicit targets, for example `Holmake --heap-size=4000 -j1 fooTheory.uo` in that directory. A bare `all` target is ambiguous and fails.
- **Clean proofs:** they must have no `cheat`, `mk_oracle_thm`, `new_axiom`, `mk_thm`, or `sorry`, and no `ASSUME` saved as a theorem. The only tag allowed is `DISK_THM`.
- **Equivalence:** an optimisation or backend change must keep the VM semantics exactly: fuel, traps and the final state.
- **Benchmarks:** they are in `bench/`. `bench/run.sh` runs the VM and `bench/run_a64.sh` runs Arm64. Results are checked against the VM, and the prototype numbers in `bench/ntl_a64.py` are labelled as prototype, not proved.

## Conventions when changing these repos

- Commit and PR text stays short. Never put process notes in repo docs.
- Syntax, semantics, CLI flags, capability numbers and halt codes are design decisions: propose them in an issue or PR, don't decide them in passing.
- Claim only what was measured or proved. Label prototype numbers as prototype.

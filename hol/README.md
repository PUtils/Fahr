<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> The core's meaning, in HOL4</h1>

**Status: begun, 2026-12-02.** What a program in [the core](../docs/grammar.md) means, as definitions in HOL4 that also run. [frc](../frc/README.md)
compiles it, and nothing here is about what frc writes: [`check`](check/README.md) checks that, one build at a time.

| Theory | What it has |
|---|---|
| [`fahrInt`](fahrIntScript.sml) | The integer types, from 4 to 256 bits, and what each [overflow mode](../docs/design.md#overflow-modes) does with a number that does not fit, with and without a range |
| [`fahr`](fahrScript.sml) | Types and their values, with arrays and structs; expressions, under `express each` and `express end`, with bit operations, `implies` and `iff`; statements, with named loops; calls, recursion, and `read` and `edit` parameters; globals; host calls |
| [`fahrTest`](fahrTestScript.sml) | 77 small examples worked out by the definition, among them `sum_to` and `count_low` from [examples](../examples). A change that alters one of them stops the build |
| [`fahrPrograms`](fahrProgramsScript.sml) | [Life](../examples/life.fahr), [the fire](../examples/fire.fahr), [`sum_to`](../examples/sum_to.fahr) and two test programs, run by the definition. [`programs.py`](programs.py) writes it: [frc](../frc/README.md) prints each program in the definition's form. What they give is what microFahr's compiler makes of the same source, and one program with what only Fahr has checks itself |
| [`fahrProve`](fahrProveScript.sml) | What a function has to show to keep its contract: a formula worked out from its statements, and the proof that it is enough. [`fahrProveLib`](fahrProveLib.sml) proves that formula by itself, for [`frc prove`](../frc/README.md#frc-prove) |
| [`fahrTbool`](fahrTboolScript.sml) | [`tbool`](../docs/design.md#three-valued-bits-tbool): the word operations frc lowers each of its operations to, on a known-zero and a known-one plane, and the fill that gives unknown positions a value |

## Proved

| Theorem | What it says |
|---|---|
| `fit_bounds` | Whatever the mode, a number put somewhere is one the destination holds |
| `fit_inside` | A number that fits is kept, in every mode |
| `fit_refused`, `fit_stops`, `fit_undef` | Only `panic`, or a range with no mode, can need a proof; only `assertive` can stop; only `panic` on a signed type with no range gives `Undefined` |
| `wrap_into_add`, `wrap_into_mul` | Wrapping a step first does not change what the sum or product wraps to |
| `write_has` | What an expression writes is a value of the type it is written to |
| `zero_has` | So is what `= 0` clears to |
| `replace_has`, `inside_has` | Writing part of a variable keeps the whole a value of its type, and a part that is lent has the part's type |
| `accept_holds` | Whatever number a host answers, the program gets a value of the type it asked for |
| `run_keeps_fixed` | A `read` parameter, and a global lent with `read`, are the same after any statement as before it, whatever it calls |
| `edited_is_gone` | A global lent with `edit` has no value under its own name for the whole call |
| `run_one_end` | A program has one way to end, whatever fuel it is run with |
| `does_loop`, `does_seq`, `does_if`, `does_call` and the like | How to show that a statement never goes wrong, ends as it should and, if asked, ends at all |
| `must_is_enough`, `shows_is_enough` | A function for which the formula holds is what its contract says, whatever calls it |
| `tand_table`, `tor_table`, `txor_table`, `tnot_table`, `timp_table`, `tiff_table` | Each `tbool` operation on the planes gives Kleene's table at every position, for a word of any length |
| `tand_valid` and the like | No operation and no constructor sets both planes at a position |
| `all_known`, `tfill_keeps`, `tfill_unknown`, `tfill_all_known` | Once every position is known, the known-one plane is the value. The fill keeps every known position and fills every unknown one |

## Host calls

A host is a function in the program: given its world, a capability and the numbers it is sent, it gives a new world, a result and the numbers it
wrote to `edit` parameters. Only numbers cross, in order, never a place in memory. A number from a host is cut down to its type. A host that
writes fewer numbers than there is room for leaves the rest as it was, and one that writes more ends the program.

## Not covered yet

`f64`, pointers and `alloc`, generics and threads. The definition starts from a program already read, with the mode at every line
worked out. [frc](../frc/README.md) does that for `fahrPrograms`, and nothing proves that it does it right. The small programs in `fahrTest` were written out by hand. A program the compiler would refuse has the meaning `Rejected`. The compiler will refuse more than that: it refuses a write that some run
could make, and the definition only one that is made.

## Building

```bash
export HOLDIR=path/to/HOL      # at 1fd05b51725df8a16a10a3ec39f78e8e6f895200, as microFahr's
cd hol && $HOLDIR/bin/Holmake
```

It takes three to six minutes, most of it the programs in `fahrPrograms`.

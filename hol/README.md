<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> The core's meaning, in HOL4</h1>

**Status: begun, 2026-12-02.** What a program in [the core](../docs/grammar.md) means, as definitions in HOL4 that also run. Nothing compiles
Fahr yet, and nothing here is about a compiler.

| Theory | What it has |
|---|---|
| [`fahrInt`](fahrIntScript.sml) | The eight integer types, and what each [overflow mode](../docs/design.md#overflow-modes) does with a number that does not fit, with and without a range |
| [`fahr`](fahrScript.sml) | Expressions, under `express each` and `express end`; statements, with named loops; calls, recursion, and `edit` parameters |
| [`fahrTest`](fahrTestScript.sml) | 36 examples worked out by the definition, among them `sum_to` and `count_low` from [examples](../examples). A change that alters one of them stops the build |

## Proved

| Theorem | What it says |
|---|---|
| `fit_bounds` | Whatever the mode, a number put somewhere is one the destination holds |
| `fit_inside` | A number that fits is kept, in every mode |
| `fit_refused`, `fit_stops`, `fit_undef` | Only `panic`, or a range with no mode, can need a proof; only `assertive` can stop; only `panic` on a signed type with no range gives `Undefined` |
| `wrap_into_add`, `wrap_into_mul` | Wrapping a step first does not change what the sum or product wraps to |
| `write_holds` | What an expression leaves in an integer variable is a value the variable's type holds |
| `run_one_end` | A program has one way to end, whatever fuel it is run with |

## Not covered yet

`f64`, structs, pointers and `alloc`, globals, hosts, bit operations, generics and threads. The definition starts from a program already read,
with the mode at every line worked out, so reading text and checking types are not here either. A program the compiler would refuse has the
meaning `Rejected`.

## Building

```bash
export HOLDIR=path/to/HOL      # at 1fd05b51725df8a16a10a3ec39f78e8e6f895200, as microFahr's
cd hol && $HOLDIR/bin/Holmake
```

It takes under a minute, most of it `count_low` counting to 600.

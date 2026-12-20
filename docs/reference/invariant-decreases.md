<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>invariant</code>, <code>decreases</code></h1>

*Proofs.*

## Synopsis

```
while (condition) invariant e { }
while (condition) decreases e { }
for (init; condition; step) invariant e decreases e { }
while (condition) invariant e1 invariant e2 decreases e { }
```

## Description

The two clauses of a loop's contract, written between a loop's header and its block. See [`while`](while.md) and [`for`](for.md) for the loops they attach to.

An `invariant` states what stays true at the top of every turn: a [`bool`](bool.md) the compiler shows holds before the loop and again after each turn, and may then use inside the loop and after it. Several `invariant` clauses may be written, each shown in turn, and a later one may lean on an earlier one.

A `decreases` names a value that falls with each turn and cannot go below a bound; it is how a loop the compiler does not otherwise recognise is shown to end. A loop must be proved to end, or it is a compile error, unless it is marked `unbound` (see [`while`](while.md)). A counting `for` is a shape the compiler recognises on its own and needs no `decreases`; any other loop that is not `unbound` needs one.

As with a function's contract (see [`requires`, `ensures`](requires-ensures.md)), these are claims, not checks kept in the running program. So far, what `frc` cannot show is a warning, `frc cannot show this, and does not use it`, and nothing relies on it: a `decreases` the compiler cannot verify is left unused rather than refused, and the loop must then end for some reason the compiler can see on its own, or it is refused.

## Example

A `while` with both clauses: the `invariant` keeps `lo` in range for later use, and the `decreases` shows the loop ends.

```fahr
ngc panic i64 main() {
    i64 in 0..20 hi = 10;
    i64 in 0..20 lo = 0;
    while (lo < hi) invariant lo >= 0 decreases hi - lo {
        lo = lo + 1;
    }
    ret lo;
}
```

Result:

```text
exit 10
```

An `invariant` lets the compiler prove an array write is in range. `c` is only ever `0` or `8`, which `invariant c >= 0` records across each turn, so `a[c]` is known to be inside the array.

```fahr
ngc panic i64 main() {
    panic u8[9] a = 0;
    i64 in -9..9 c = 1;
    for (panic i64 i = 0; i < 10; i++) invariant c >= 0 {
        a[c] = 1;
        c = 8 - c;
    }
    a[c] = 1;
    ret 0;
}
```

Result:

```text
exit 0
```

A loop the compiler cannot show ends, with no `decreases` and no `unbound`, is refused.

```fahr-refused
ngc void flip(bool b) {
    while (b) {
        b = not b;
    }
}
```

The compiler reports `nothing shows that this loop ends. Say what gets smaller with each turn, as in decreases n - i, or put unbound in front if it need not end`.

## In HOL4

A loop is `Loop name c step body` in the `fahr` theory, shared with [`while`](while.md) and [`for`](for.md). The `invariant` and `decreases` clauses are not part of that term: `frc hol` prints the `Loop` with its condition, step and body only, and drops the clauses. They are compile-time proof obligations, not constructors of the theory's statement form, and so are not covered by the theory's program form.

## See also

[`while`](while.md), [`for`](for.md), [`requires`, `ensures`](requires-ensures.md), [`break`](break.md), [`in`, `..`](in.md)

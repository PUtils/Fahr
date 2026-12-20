<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Proof</h1>

*Concepts.*

## Synopsis

```
100 / d         // refused unless d is proved to be other than 0
xs[i]           // refused unless i is proved inside xs
a + b           // on panic u8, refused unless the sum is proved not to wrap
```

## Description

The compiler proves a set of facts about every program *by itself*, with no annotation from the programmer. Where it cannot prove one, the program does not compile. These are the standing guarantees:

- **An index is inside its array.** A constant past the end is a compile error; a variable index must be proved in range, usually by a test or a [range type](range-type.md).
- **A divisor is not zero.** `a / b` and `a % b` are refused unless `b` is proved to be other than 0.
- **Arithmetic stays in its type.** On a `panic` unsigned type a result must be proved not to wrap; on a range type with no mode every write must be proved in range.
- **A value is not [`Undefined`](is-undefined.md) where that would matter** — before a condition, an index, a divisor or a host-call argument. A possibly-`Undefined` value must be tested first.

The compiler learns these facts from the shapes it already understands: range types, C-style `for` loops, and `if` tests that narrow a value. A fact once proved needs no check while the program runs, so the proof costs nothing at run time; the build lists what it proved and what it left out.

This page is the compiler's *automatic* proving. The facts the programmer states and the compiler then checks — `requires`, `ensures`, `invariant`, `decreases` — are contracts, under [Proofs](README.md#proofs); and the harder obligations are discharged in HOL4 by [`frc prove`](../../frc).

## Example

A test narrows a value so the compiler can prove what follows. Here `if (d > 0)` proves the divisor is other than 0, so the division inside needs no run-time check of its own.

```fahr
ngc panic i64 divide(panic i64 in 0..100 n, panic i64 in 0..100 d) {
    if (d > 0) { ret n / d; }
    ret 0;
}
ngc panic i64 main() {
    panic i64 q = divide(84, 2);
    if (q is Undefined) { ret 0; }
    ret q;
}
```

Result:

```text
exit 42
```

A divisor that cannot be proved non-zero is refused.

```fahr-refused
ngc panic i64 ratio(panic i64 in 0..9 b) {
    ret 100 / b;
}
```

The compiler reports `this divisor is not proved to be other than 0`.

An index that cannot be proved inside its array is refused. Here `i` ranges over `0..9` but the array holds 3, so `i` could be past the end.

```fahr-refused
ngc panic i64 main() {
    panic i64[3] xs = 0;
    panic i64 in 0..9 i = 5;
    xs[i] = 1;
    ret 0;
}
```

The compiler reports `this index is not proved to be inside the array, whose length is 3`.

Unsigned arithmetic that cannot be proved not to wrap is refused.

```fahr-refused
ngc panic u8 add(panic u8 a, panic u8 b) {
    ret a + b;
}
```

The compiler reports `this could go past the ends of panic u8`.

## Notes

Automatic proving and overflow modes work together. `panic` on an unsigned type is the one that *must be proved*; the other [overflow modes](overflow-modes.md) — `clamp`, `modulo`, `assertive`, `wassertive` — instead say what to do with a value that does not fit, so they need no proof that it fits. Choosing a mode and narrowing a value with a test are the two ways to satisfy the compiler.

## In HOL4

The guarantees are properties of the semantics the `fahr` and `fahrInt` theories in [hol/](../../hol) define, rather than a single construct. A range's bound is `holds d`, which says a ranged value lies in `[from d, to d)`; an operation's result is classified by `fit`, whose `Refused` case is exactly the write the compiler must reject; and `Undefined` is a value the semantics propagate through arithmetic and refuse to divide or index by. The obligations the compiler discharges — that `fit` never reaches `Refused`, that an index satisfies `holds`, that a value is not `Undefined` where it is used — are proof obligations over these definitions, checked by the compiler and, for the harder ones, by [`frc prove`](../../frc) in HOL4; they are not themselves constructors of the theory's statement form.

## See also

[`requires`, `ensures`](requires-ensures.md), [`invariant`, `decreases`](invariant-decreases.md), [`assert`](assert.md), [`is Undefined`](is-undefined.md), [range types](range-type.md), [overflow modes](overflow-modes.md)

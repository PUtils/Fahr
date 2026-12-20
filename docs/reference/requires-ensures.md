<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>requires</code>, <code>ensures</code></h1>

*Proofs.*

## Synopsis

```
T name(params) requires condition { }
T name(params) ensures condition { }
T name(params) requires c1 requires c2 ensures c3 { }
```

## Description

A function's contract. A `requires` clause is a precondition: a [`bool`](bool.md) that must hold wherever the function is called. An `ensures` clause is a postcondition: a `bool` that holds of the result wherever the function returns. Both are written between the parameter list and the body, in any number and in any order, and the compiler reads and type-checks them as it does the rest of the code.

Inside a contract, `ret` (also spelled `return`, see [`ret`](ret.md)) stands for the function's result, so `ensures ret >= 0` says the returned value is never negative. A parameter names its value as the function was entered; where the function writes a parameter, later clauses see the new value.

The compiler checks a contract the way it checks the rest of a proof. A `requires` must be shown to hold at each call, from what is known about the arguments there; a call that cannot be shown to keep it is a compile error. An `ensures` is shown to hold at each return, and is then known to the caller: `panic i64 x = f(...)` where `f` has `ensures ret > 5` lets the caller treat `x` as greater than 5 without a test of its own.

A contract is a claim, not a check kept in the running program: what is shown needs nothing at run time. So far, what `frc` cannot show is a warning, `frc cannot show this, and does not use it`, and nothing relies on it; [`frc prove`](../../frc) has HOL4 prove the harder ones. For the runtime counterpart, a claim checked while the program runs, see [`assert`](assert.md).

## Example

A function states what it needs and what it gives, and both are checked. The postcondition `ret >= 2` is known at the call, so the result feeds straight into the exit code.

```fahr
ngc panic i64 twiceAtLeastTwo(i64 in 0..50 n)
    requires n >= 1
    ensures ret >= 2
{
    ret n * 2;
}

ngc panic i64 main() {
    panic i64 x = twiceAtLeastTwo(10);
    if (x is Undefined) { ret 0; }
    ret x;
}
```

Result:

```text
exit 20
```

An `ensures` carries forward: here it proves the divisor is not zero, so the division needs no test of its own.

```fahr
ngc panic i64 atLeastOne(i64 in 0..9 n)
    ensures ret >= 1
{
    ret n + 1;
}

ngc panic i64 main() {
    panic i64 d = atLeastOne(4);
    ret 100 / d;
}
```

Result:

```text
exit 20
```

A call that does not keep a `requires` is refused. `twiceAtLeastTwo(0)` breaks `requires n >= 1`.

```fahr-refused
ngc panic i64 twiceAtLeastTwo(i64 in 0..50 n)
    requires n >= 1
    ensures ret >= 2
{
    ret n * 2;
}

ngc panic i64 main() {
    panic i64 x = twiceAtLeastTwo(0);
    if (x is Undefined) { ret 0; }
    ret x;
}
```

The compiler reports `this call is not shown to keep what twiceAtLeastTwo requires: n >= 1`.

## Notes

A contract is any `bool` that changes nothing. The design also gives `forall (i in 0..n) xs[i] >= 0`, `exists (i in 0..n) xs[i] == 0`, `old(x)` for a parameter's value on entry, and calls to pure functions: see [loops and contracts](../design.md#loops-and-contracts). `frc` does not check these yet; a clause that uses a call, `forall`, `exists` or `old` is taken with the warning `this has a call, forall, exists or old, which frc does not check yet`, so it is not relied on. This page documents what the current compiler checks.

## In HOL4

The contract is not part of the program term the `fahr` theory defines. `frc hol` prints a function as a `Fun` term made of its parameters and body, with no `requires` or `ensures`: the clauses are proof obligations that [`frc prove`](../../frc) discharges in HOL4, not constructors of the theory's statement form. The theory's form is covered once a definition expresses the contract; it is not covered now.

## See also

[`invariant`, `decreases`](invariant-decreases.md), [`ret`](ret.md), [`assert`](assert.md), [`in`, `..`](in.md), [`is Undefined`](is-undefined.md)

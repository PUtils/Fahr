<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>implies</code>, <code>==&gt;</code></h1>

*Operators.*

## Synopsis

```
a implies b
a ==> b
```

## Description

Logical implication of two [`bool`](bool.md) values, giving a `bool`. `implies` and `==>` are two spellings of the one operator, and mean exactly the same. `=>` is not used for it, as it sits too close to `>=`; that arrow is the [arm arrow](arrow.md) of `match` and `switch`. Both sides must be `bool`.

`a implies b` is false in one case only — `a` true and `b` false — and true otherwise. It is the same as `not a or b`. Like [`or`](or.md) it is short: when `a` is false the result is already true, so `b` is not worked out.

**It binds looser than [`or`](or.md), and groups to the right:** `a implies b implies c` is `a implies (b implies c)`. It is looser than the arithmetic, comparison and other logical operators, so a plain condition on each side needs no parentheses, as in `i > 0 ==> a[i] > 0`. See [operator precedence](precedence.md).

Implication reads the same in a [contract](requires-ensures.md) — in `requires`, `ensures` or `invariant` — as in ordinary code: `invariant n >= 0 ==> n < 100`.

## Example

With no rain the implication holds whatever `wet` is, so `rain implies wet` is true here and this returns 1.

```fahr
ngc panic i64 main() {
    bool rain = false;
    bool wet  = true;
    ret (rain implies wet) ? 1 : 0;
}
```

Result:

```text
exit 1
```

The one false case is a true left with a false right; `==>` is the same operator.

```fahr
ngc panic i64 main() {
    ret (true ==> false) ? 1 : 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The `fahr` theory has no node of its own for implication: the compiler writes `a implies b` as `Or (Not a) b`, and the theory works it out as that — `Or` is short, giving `Bool T` without touching `b` once `Not a` is true. See `Or` and `Not` in the `fahr` theory in [hol/](../../hol). An implication with a call on either side is not yet put into the theory's form.

## See also

[`iff`](iff.md), [`or`](or.md), [`not`](not.md), [the arm arrow `=>`](arrow.md), [implication and equivalence](../design.md#implication-and-equivalence)

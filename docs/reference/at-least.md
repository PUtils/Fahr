<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&gt;=</code> at least</h1>

*Operators.*

## Synopsis

```
a >= b
```

## Description

Gives `true` when `a` is above `b` or equal to it, as a [`bool`](bool.md). It is [`<=`](at-most.md) with its sides swapped: `a >= b` is `b <= a`. Both sides are the same type and must be proved to hold a value, and comparisons do not chain.

## Example

```fahr
ngc bool f() {
    ret 5 >= 2;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The expression is `Compare AtMost` with its two sides swapped, so `a >= b` is worked out as `b <= a`: see the `fahr` theory in [hol/](../../hol).

## See also

[greater than](greater.md), [at most](at-most.md), [equal to](equal.md)

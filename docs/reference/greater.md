<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&gt;</code> greater than</h1>

*Operators.*

## Synopsis

```
a > b
```

## Description

Gives `true` when `a` is above `b`, as a [`bool`](bool.md). It is [`<`](less.md) with its sides swapped: `a > b` is `b < a`. Both sides are the same type and must be proved to hold a value, and comparisons do not chain.

## Example

```fahr
ngc bool f() {
    ret 5 > 2;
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

The expression is `Compare Less` with its two sides swapped: see the `fahr` theory in [hol/](../../hol).

## See also

[less than](less.md), [equal to](equal.md)

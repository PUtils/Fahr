<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&lt;=</code> at most</h1>

*Operators.*

## Synopsis

```
a <= b
```

## Description

Gives `true` when `a` is below `b` or equal to it, as a [`bool`](bool.md). Both sides are the same type and must be proved to hold a value, since comparing with `Undefined` has no answer. Comparisons do not chain, so `a <= b <= c` is a compile error. It is the companion of [`<`](less.md): `a <= b` holds exactly when `a < b` or `a == b`.

## Example

```fahr
ngc bool f() {
    ret 2 <= 2;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

Chaining is refused.

```fahr-refused
ngc void f() {
    bool b = 1 <= 2 <= 3;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `Compare AtMost`, whose value is `Bool (a <= b)`: see the `fahr` theory in [hol/](../../hol).

## See also

[less than](less.md), [at least](at-least.md), [equal to](equal.md), [if, else](if.md)

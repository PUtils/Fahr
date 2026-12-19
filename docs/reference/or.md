<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>or</code></h1>

*Operators.*

## Synopsis

```
a or b
```

## Description

Logical or of two [`bool`](bool.md) values, giving a `bool`. It is short: the right side is worked out only when the left is `false`. Both sides must be `bool`, so `or` on numbers is a compile error. In Fahr `or` stays logical, separate from the bitwise operators.

## Example

```fahr
ngc bool f() {
    ret true or false;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

Numbers are not conditions.

```fahr-refused
ngc void f() {
    bool b = 1 or 0;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `Or a b`; `eval` works out `a`, and when it is true gives `Bool T` without touching `b`, otherwise works out `b`: see the `fahr` theory in [hol/](../../hol).

## See also

[`and`](and.md), [`not`](not.md), [bool](bool.md)

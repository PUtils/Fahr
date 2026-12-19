<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>and</code></h1>

*Operators.*

## Synopsis

```
a and b
```

## Description

Logical and of two [`bool`](bool.md) values, giving a `bool`. It is short: the right side is worked out only when the left is `true`. Both sides must be `bool`, so `1 and 2` on numbers is a compile error. In Fahr `and` stays logical; the bitwise operators are separate, and the keyword `&` in front of a value takes its address.

## Example

```fahr
ngc bool f() {
    ret true and false;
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
    bool b = 1 and 2;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `And a b`; `eval` works out `a`, and when it is true works out `b`, otherwise gives `Bool F` without touching `b`: see the `fahr` theory in [hol/](../../hol).

## See also

[`or`](or.md), [`not`](not.md), [bool](bool.md)

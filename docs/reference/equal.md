<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>==</code> equal to</h1>

*Operators.*

## Synopsis

```
a == b
```

## Description

Compares two values of the same type, giving a [`bool`](bool.md). Both sides have to be proved to hold a value, since comparing with `Undefined` has no answer. Comparisons do not chain, so `a == b == c` is a compile error.

## Example

```fahr
ngc bool f() {
    ret 3 == 3;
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
    bool b = 1 == 2 == 3;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `Compare Equal`, whose value is `Bool (a = b)`: see the `fahr` theory in [hol/](../../hol).

## See also

[not equal to](not-equal.md), [less than](less.md), [if, else](if.md)

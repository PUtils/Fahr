<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&lt;</code> less than</h1>

*Operators.*

## Synopsis

```
a < b
```

## Description

Gives `true` when `a` is below `b`, as a [`bool`](bool.md). Both sides are the same type and must be proved to hold a value. Comparisons do not chain, so `a < b < c` is a compile error. In a condition, `<` is what proves a value is inside a range.

## Example

```fahr
ngc bool f() {
    ret 2 < 5;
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
    bool b = 1 < 2 < 3;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `Compare Less`, whose value is `Bool (a < b)`: see the `fahr` theory in [hol/](../../hol).

## See also

[greater than](greater.md), [equal to](equal.md), [if, else](if.md)

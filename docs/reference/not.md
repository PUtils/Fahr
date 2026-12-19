<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>not</code></h1>

*Operators.*

## Synopsis

```
not a
```

## Description

Logical not of a [`bool`](bool.md), giving the other `bool`. Its operand must be a `bool`, so `not 5` on a number is a compile error. The spelling `not` binds loosely; the tight spelling `!` is the same operation. Bitwise not is a separate operator, `~`, and is not covered here.

## Example

```fahr
ngc bool f() {
    ret not true;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A number is not a condition.

```fahr-refused
ngc void f() {
    bool b = not 5;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The expression is `Not a`; `eval` works out `a` as a truth value and gives `Bool (~b)`: see the `fahr` theory in [hol/](../../hol).

## See also

[`and`](and.md), [`or`](or.md), [bool](bool.md)

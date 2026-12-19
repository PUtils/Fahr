<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>%</code> remainder</h1>

*Operators.*

## Synopsis

```
a % b
```

## Description

The remainder of dividing the first number by the second, both the same type. It follows the sign of the first operand, so `-7 % 3` is -1, matching [`/`](divide.md), which cuts towards zero. As with division, the second operand is proved not to be zero, or it is a compile error. Both sides must be proved to hold a value.

## Example

```fahr
ngc panic i64 main() {
    panic i64 r = 42 % 5;
    ret 0;
}
```

Result:

```text
exit 0
```

A zero second operand is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 r = 1 % 0;
    ret 0;
}
```

## In HOL4

The expression is `Bin Remainder a b`, and `arith Remainder a b = if b = 0 then NONE else SOME (a rem b)`, where `rem` takes the sign of `a`; a zero second operand has no result, so the compiler must prove it does not happen: see the `fahr` theory in [hol/](../../hol).

## See also

[`/` division](divide.md), [`+` addition](add.md)

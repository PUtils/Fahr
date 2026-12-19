<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>/</code> division</h1>

*Operators.*

## Synopsis

```
a / b
```

## Description

Divides the first number by the second, both the same type, cutting the result towards zero: `7 / 2` is 3 and `-7 / 2` is -3. The divisor is proved not to be zero, so a division that could divide by zero is a compile error. The result follows the [overflow mode](../design.md#overflow-modes) of where it is written. Both sides must be proved to hold a value.

## Example

```fahr
ngc panic i64 main() {
    panic i64 q = 84 / 2;
    ret 0;
}
```

Result:

```text
exit 0
```

Division by zero is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 q = 1 / 0;
    ret 0;
}
```

## In HOL4

The expression is `Bin Divide a b`, and `arith Divide a b = if b = 0 then NONE else SOME (a quot b)`, where `quot` cuts towards zero; a zero divisor has no result, so the compiler must prove it does not happen: see the `fahr` theory in [hol/](../../hol).

## See also

[`%` remainder](remainder.md), [`*` multiplication](multiply.md), [overflow modes](modulo.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>-</code> subtraction</h1>

*Operators.*

## Synopsis

```
a - b
```

## Description

Subtracts the second number from the first; both are the same type. Like [`+`](add.md), it carries no overflow mode of its own and follows the [overflow mode](../design.md#overflow-modes) of where it is written. A difference below an unsigned type's zero is handled by that mode: `clamp u8` stays at 0, `modulo u8` wraps, and `panic u8` is refused unless the difference is proved not to go below zero. Both sides must be proved to hold a value.

## Example

```fahr
ngc panic i64 main() {
    panic i64 d = 50 - 8;
    ret 0;
}
```

Result:

```text
exit 0
```

Under `clamp`, a difference below zero on an unsigned type stays at zero.

```fahr
ngc panic i64 main() {
    clamp u8 a = 10;
    clamp u8 b = a - 100;
    ret 0;
}
```

Result:

```text
exit 0
```

A difference `panic` on an unsigned type cannot prove in range is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 d = 10 - 100;
    ret 0;
}
```

## In HOL4

The expression is `Bin Minus a b`, and `arith Minus a b = SOME (a - b)`; the difference is then fitted to the destination of where it is written, by that destination's mode: see the `fahr` theory in [hol/](../../hol).

## See also

[`+` addition](add.md), [`*` multiplication](multiply.md), [overflow modes](modulo.md)

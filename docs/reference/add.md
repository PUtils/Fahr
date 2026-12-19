<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>+</code> addition</h1>

*Operators.*

## Synopsis

```
a + b
```

## Description

Adds two numbers of the same type. It carries no overflow mode of its own: the result follows the [overflow mode](../design.md#overflow-modes) of where it is written, whatever the operands' modes are. So `panic u8 s = x + y;` is a compile error unless the sum is proved to be at most 255, while `clamp u8 s = x + y;` stops at 255. Both sides must be proved to hold a value, since adding to `Undefined` has no answer.

With `express each`, the default, each `+` fits its own result; [`fahr.config`](../design.md#the-project-config) can set `express end` to fit once at the end instead.

## Example

```fahr
ngc panic i64 main() {
    panic i64 s = 20 + 22;
    ret 0;
}
```

Result:

```text
exit 0
```

Under `clamp`, a sum past the type's top stays there.

```fahr
ngc panic i64 main() {
    clamp u8 a = 200;
    clamp u8 b = a + 100;
    ret 0;
}
```

Result:

```text
exit 0
```

A sum that `panic` on an unsigned type cannot prove in range is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 s = 200 + 100;
    ret 0;
}
```

## In HOL4

The expression is `Bin Plus a b`, and `arith Plus a b = SOME (a + b)`; the sum is then fitted to the destination of where it is written, by that destination's mode: see the `fahr` theory in [hol/](../../hol).

## See also

[`-` subtraction](subtract.md), [`*` multiplication](multiply.md), [overflow modes](modulo.md)

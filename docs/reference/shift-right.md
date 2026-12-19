<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&gt;&gt;</code> shift right</h1>

*Operators.*

## Synopsis

```
a >> n
```

## Description

Shifts the bits of `a` right by `n`. On a **signed** type it keeps the sign, so the top bit is copied down and `-8 >> 1` is `-4`; on an **unsigned** type zeros come in at the top. Like `<<`, it works on the bits of the type the expression follows and carries no [overflow mode](../design.md#overflow-modes) of its own.

The amount `n` is proved smaller than the type's width, as for `<<`, or the shift is refused. An `Undefined` operand gives `Undefined`.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 80;
    ret (a >> 3) as i64;
}
```

Result:

```text
exit 10
```

On a signed type the sign is kept.

```fahr
ngc panic i64 main() {
    modulo i8 a = -8;
    modulo i8 r = a >> 1;
    ret (r as i64) + 14;
}
```

Result:

```text
exit 10
```

A shift by the width or more, with a constant amount, is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 a = 1;
    panic u8 b = a >> 8;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `>>` is `Shr`, a constructor of the `op` type. `opr t Shr a b = if shift_ok t b then SOME (a / & (2 ** Num b)) else NONE`, where the integer division rounds towards negative infinity and so keeps the sign: see the `fahr` theory in [hol/](../../hol).

## See also

[`<<` shift left](shift-left.md), [`|>>` rotate right](rotate-right.md), [`x#n`](bit.md), [overflow modes](modulo.md)

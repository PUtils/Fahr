<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&lt;&lt;|</code> rotate left</h1>

*Operators.*

## Synopsis

```
a <<| n
```

## Description

Rotates the bits of `a` left by `n`: bits that leave the top come back at the bottom, so no bit is lost. With `u8 x = 0b1000_0001`, `x <<| 1` is `0b0000_0011`. It works on the bits of the type the expression follows, over that type's width.

The amount `n` is proved smaller than the type's width, as for a shift, or the rotate is refused. An `Undefined` operand gives `Undefined`.

## Example

```fahr
ngc panic i64 main() {
    modulo u8 x = 129;
    ret (x <<| 1) as i64;
}
```

Result:

```text
exit 3
```

A rotate by the width or more, with a constant amount, is refused.

```fahr-refused
ngc panic i64 main() {
    modulo u8 a = 1;
    modulo u8 b = a <<| 8;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `<<|` is `Rotl`, a constructor of the `op` type. `opr t Rotl a b = if shift_ok t b then SOME (rotl t a (Num b)) else NONE`, with `rotl` moving the bits round the type's width: see the `fahr` theory in [hol/](../../hol).

## See also

[`|>>` rotate right](rotate-right.md), [`<<` shift left](shift-left.md), [`x#n`](bit.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>|&gt;&gt;</code> rotate right</h1>

*Operators.*

## Synopsis

```
a |>> n
```

## Description

Rotates the bits of `a` right by `n`: bits that leave the bottom come back at the top, so no bit is lost. With `u8 x = 0b1000_0001`, `x |>> 1` is `0b1100_0000`. It works on the bits of the type the expression follows, over that type's width.

The amount `n` is proved smaller than the type's width, as for a shift, or the rotate is refused. An `Undefined` operand gives `Undefined`.

## Example

```fahr
ngc panic i64 main() {
    modulo u8 x = 129;
    ret (x |>> 1) as i64;
}
```

Result:

```text
exit 192
```

A rotate by the width or more, with a constant amount, is refused.

```fahr-refused
ngc panic i64 main() {
    modulo u8 a = 1;
    modulo u8 b = a |>> 8;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `|>>` is `Rotr`, a constructor of the `op` type. `opr t Rotr a b = if shift_ok t b then SOME (rotl t a ((width t - Num b) MOD width t)) else NONE`, a right rotate given as a left rotate by the complement: see the `fahr` theory in [hol/](../../hol).

## See also

[`<<|` rotate left](rotate-left.md), [`>>` shift right](shift-right.md), [`x#n`](bit.md)

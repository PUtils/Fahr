<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&lt;&lt;</code> shift left</h1>

*Operators.*

## Synopsis

```
a << n
```

## Description

Shifts the bits of `a` left by `n`, with zeros coming in at the low end and bits falling off the high end. It works on the bits of the type the expression follows. `<<` follows no [overflow mode](../design.md#overflow-modes) of its own: bits that leave the top are dropped whatever the mode, so with `clamp u8 x = 200;`, `x << 1` is 144.

The amount `n` is proved smaller than the type's width. A shift by the width or more has no single answer on every machine, so it is refused unless `n` is proved in range, by a test such as `if (n in 0..8)` or a range on `n`'s type. An `Undefined` operand gives `Undefined`, as in arithmetic. In [precedence](../design.md#bit-operations) a shift binds tighter than a comparison and looser than `+`.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 1;
    ret (a << 3) as i64;
}
```

Result:

```text
exit 8
```

A shift by the width or more, with a constant amount, is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 a = 1;
    panic u8 b = a << 8;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `<<` is `Shl`, a constructor of the `op` type. `opr t Shl a b = if shift_ok t b then SOME (from_bits t (unsigned t (a * & (2 ** Num b)))) else NONE`, where `shift_ok t n <=> 0 <= n /\ n < & (width t)`: see the `fahr` theory in [hol/](../../hol).

## See also

[`>>` shift right](shift-right.md), [`<<|` rotate left](rotate-left.md), [`x#n`](bit.md), [overflow modes](modulo.md)

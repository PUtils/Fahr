<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>^</code> bitwise xor</h1>

*Operators.*

## Synopsis

```
a ^ b
```

## Description

Bitwise exclusive or of `a` and `b`: each bit of the result is set where the two operands differ in that bit. It is xor as in C. Both operands are integers, so `^` on a [`bool`](bool.md) is a compile error; the logical operators are separate. It works on the bits of the type the expression follows and follows no [overflow mode](../design.md#overflow-modes) of its own. An `Undefined` operand gives `Undefined`, as in arithmetic.

In [precedence](../design.md#bit-operations), as in Rust, `^` sits between the two bitwise words: it binds looser than `&&` (bitwise and) and tighter than `||` (bitwise or), and all three bind tighter than a comparison.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 6;
    panic u8 b = 3;
    ret (a ^ b) as i64;
}
```

Result:

```text
exit 5
```

Both operands must be integers, so `^` on a `bool` is refused.

```fahr-refused
ngc void f() {
    bool b = true ^ false;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `^` is `BitXor`, a constructor of the `op` type. `opr t BitXor a b = SOME (bitwise t (\x y. x <> y) a b)`, where `bitwise t f a b = from_bits t (& (bits_op (width t) f (Num (unsigned t a)) (Num (unsigned t b))))` runs the bit function over the two numbers read as the type's width: see the `fahr` theory in [hol/](../../hol).

## See also

[`&&`, `||` bitwise and, or](bitwise-and-or.md), [`~` bitwise not](bitwise-not.md), [`<<` shift left](shift-left.md), [`and`](and.md)

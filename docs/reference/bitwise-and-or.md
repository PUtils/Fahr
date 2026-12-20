<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&&</code> <code>||</code> bitwise and, or</h1>

*Operators.*

## Synopsis

```
a && b
a || b
```

## Description

`&&` is bitwise and, and `||` is bitwise or. Each bit of the result comes from the two operands' bits in that place: `&&` sets a bit where both are set, `||` where either is. This is **the reverse of C**, where `&&` and `||` are the logical operators: in Fahr the logical ones are the single [`&`](and.md) and [`|`](or.md). A C programmer's `a && b` therefore means something else here. A file can swap the two meanings with the `cbit` option in the [project config](../design.md#the-project-config); the file itself does not say which it uses.

Both operands are integers, so `&&` and `||` on a [`bool`](bool.md) are a compile error. They work on the bits of the type the expression follows and follow no [overflow mode](../design.md#overflow-modes) of their own. An `Undefined` operand gives `Undefined`, as in arithmetic.

In [precedence](../design.md#bit-operations), as in Rust, `&&` binds tighter than [`^`](xor.md) and `^` tighter than `||`, and all three bind tighter than a comparison. So `x && 1 == 0` is `(x && 1) == 0`, where C reads it as `x && (1 == 0)`.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 6;
    panic u8 b = 3;
    ret (a && b) as i64;
}
```

Result:

```text
exit 2
```

Bitwise or of the same two numbers.

```fahr
ngc panic i64 main() {
    panic u8 a = 6;
    panic u8 b = 3;
    ret (a || b) as i64;
}
```

Result:

```text
exit 7
```

Both operands must be integers, so a `bool` is refused.

```fahr-refused
ngc void f() {
    bool b = true && false;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `&&` is `BitAnd` and `||` is `BitOr`, constructors of the `op` type. `opr t BitAnd a b = SOME (bitwise t $/\ a b)` and `opr t BitOr a b = SOME (bitwise t $\/ a b)`, where `bitwise t f a b = from_bits t (& (bits_op (width t) f (Num (unsigned t a)) (Num (unsigned t b))))` runs the bit function over the two numbers read as the type's width: see the `fahr` theory in [hol/](../../hol).

## See also

[`^` bitwise xor](xor.md), [`~` bitwise not](bitwise-not.md), [`and`, `&`](and.md), [`or`, `|`](or.md), [`<<` shift left](shift-left.md)

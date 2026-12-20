<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>~</code> bitwise not</h1>

*Operators.*

## Synopsis

```
~a
```

## Description

Bitwise not: flips every bit of `a`, giving a value of the same type. It is `~` as in C, and it is a separate operator from logical [`not`](not.md), whose tight spelling is `!`. Its operand is an integer, so `~` on a [`bool`](bool.md) is a compile error. It works on the bits of the type the expression follows and follows no [overflow mode](../design.md#overflow-modes) of its own, so on `panic u8` the result stays inside the type: `~0` is 255. An `Undefined` operand gives `Undefined`.

In [precedence](../design.md#bit-operations) `~` is unary and binds as tightly as `!` and unary `-`, tighter than `as`.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 0;
    ret (~a) as i64;
}
```

Result:

```text
exit 255
```

The operand must be an integer, so `~` on a `bool` is refused.

```fahr-refused
ngc void f() {
    bool b = ~true;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `~` is `Flip`, applied to one expression. `flip t a = from_bits t (size t - 1 - unsigned t a)`, which is the type's all-ones value less the number read as its width, so every bit flips: see the `fahr` theory in [hol/](../../hol).

## See also

[`not`, `!`](not.md), [`^` bitwise xor](xor.md), [`&&`, `||` bitwise and, or](bitwise-and-or.md), [`<<` shift left](shift-left.md)

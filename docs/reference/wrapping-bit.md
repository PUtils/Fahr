<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>x##n</code> one bit, index wrapped</h1>

*Operators.*

## Synopsis

```
bool b = x##n;
x##n = v;
```

## Description

`x##n` is bit `n` of `x`, counting from 0 at the low end, as a `bool`, with `n` taken round the type's width. It is the wrapping companion of [`x#n`](bit.md): where `x#n` refuses an index past the width, `x##n` takes the index modulo the width, so it always compiles. On a `panic u8`, whose width is 8, `x##8` is bit 0, `x##9` is bit 1, and so on. The bits are those of the type the expression follows.

Like `x#n`, it reads a bit and, written on the left of `=`, sets, clears or flips one: `x##n = true` sets it, `x##n = false` clears it, `x##n = !x##n` flips it. The same current limits as `x#n` apply to the set form `x##n = v`: it is refused when `x`'s type has a [range](../design.md#overflow-modes), and when there is a call in `x` or in `v`. In [precedence](../design.md#bit-operations) `x##n` binds tightest, with `x#n` and the postfix operators.

## Example

An index past the width wraps: on a `panic u8`, `a##8` is bit 0.

```fahr
ngc panic i64 main() {
    panic u8 a = 1;
    bool b = a##8;
    if (b) { ret 1; }
    ret 0;
}
```

Result:

```text
exit 1
```

The set form wraps its index too, so `a##8 = true` sets bit 0.

```fahr
ngc panic i64 main() {
    panic u8 a = 0;
    a##8 = true;
    ret a as i64;
}
```

Result:

```text
exit 1
```

The non-wrapping `x#n` refuses the same index, where `x##n` wraps it.

```fahr-refused
ngc panic i64 main() {
    panic u8 a = 1;
    bool b = a#8;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `x##n` is `Bit T t x n`, where the first argument is the wrap flag, set for `##` and clear for `#`. `bit_at t wrap a n` with `wrap` true is `SOME (bit_of (Num (n % & (width t))) (Num (unsigned t a)))`, so the index is taken modulo the width and never refused; `bit_of k a = ODD (a DIV 2 ** k)` reads the bit: see the `fahr` theory in [hol/](../../hol).

## See also

[`x#n` one bit](bit.md), [`with`](with.md), [`<<` shift left](shift-left.md), [`>>` shift right](shift-right.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>x#n</code> one bit</h1>

*Operators.*

## Synopsis

```
bool b = x#n;
x#n = v;
```

## Description

`x#n` is bit `n` of `x`, counting from 0 at the low end, as a `bool`. It reads a bit, and, written on the left of `=`, sets, clears or flips one: `x#n = true` sets it, `x#n = false` clears it, `x#n = !x#n` flips it. The bits are those of the type the expression follows.

A constant `n` past the type's width is a compile error; the wrapping form `x##n` takes `n` round the width instead, and always compiles. A variable index is proved in range, as an array index is.

Setting a bit, `x#n = v`, is more limited for now. It is refused when `x`'s type has a [range](../design.md#overflow-modes), and when there is a call in `x` or in `v`. The workaround for a call is a local variable: `i = g(); a[i]#0 = true;` lifts the call out, and the same for the value, `b = h(); a#0 = b;`.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 5;
    bool b = a#2;
    if (b) { ret 1; }
    ret 0;
}
```

Result:

```text
exit 1
```

A bit is set by assigning to it.

```fahr
ngc panic i64 main() {
    panic u8 a = 0;
    a#3 = true;
    ret a as i64;
}
```

Result:

```text
exit 8
```

A constant index past the width is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 a = 1;
    bool b = a#8;
    ret 0;
}
```

Setting a bit of a number that has a range is not compiled yet.

```fahr-refused
ngc panic i64 main() {
    i64 in 0..255 a = 5;
    a#0 = true;
    ret 0;
}
```

A call in `x` of `x#n = v` is not compiled yet.

```fahr-refused
ngc panic u8 g() { ret 2; }
ngc panic i64 main() {
    panic u8[3] a = 0;
    a[g()]#0 = true;
    ret 0;
}
```

A call in `v` of `x#n = v` is not compiled yet.

```fahr-refused
ngc bool h() { ret true; }
ngc panic i64 main() {
    panic u8 a = 0;
    a#0 = h();
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `x#n` is `Bit F t x n` and the wrapping `x##n` is `Bit T t x n`, where the first argument is the wrap flag. `bit_at t wrap a n` reads the bit, built on `bit_of k a = ODD (a DIV 2 ** k)`, and with `wrap` false it refuses an `n` that is not smaller than the width: see the `fahr` theory in [hol/](../../hol).

## See also

[`x##n` index wrapped](wrapping-bit.md), [`with`](with.md), [`<<` shift left](shift-left.md), [`>>` shift right](shift-right.md)

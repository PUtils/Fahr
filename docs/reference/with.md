<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>with</code> set a bit in a copy</h1>

*Operators.*

## Synopsis

```
x with #n = v
```

## Description

Gives a copy of `x` with bit `n` set to the `bool` `v`, leaving `x` itself unchanged. It works with both bit indexes: `x with #n = v`, where a constant `n` past the width is refused, and the wrapping `x with ##n = v`, which always compiles. The value reaches to the end of the expression, so `x with #3 = a | b` sets bit 3 to `a | b`.

`with` on a number that has a [range](../design.md#overflow-modes) is not compiled yet. This is the same open question as setting a bit of a ranged number with [`x#n = v`](bit.md), and the two are refused together.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 1;
    ret (a with #3 = true) as i64;
}
```

Result:

```text
exit 9
```

`with` on a number that has a range is not compiled yet.

```fahr-refused
ngc panic i64 main() {
    i64 in 0..255 a = 5;
    i64 in 0..255 b = a with #1 = true;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `x with #n = v` is `WithBit F t x n v` and `x with ##n = v` is `WithBit T t x n v`, where the first argument is the wrap flag. `with_bit t wrap a n v` gives the number whose bit `n` is `v` and whose other bits are those of `a`: see the `fahr` theory in [hol/](../../hol).

## See also

[`x#n`](bit.md), [`<<` shift left](shift-left.md)

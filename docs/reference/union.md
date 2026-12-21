<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>union</code></h1>

*Types.*

## Description

Fahr has no `union`. Where C overlaps several types in one slot of memory and leaves the program to track which is in use, Fahr uses an [`enum`](enum.md) with payloads: each variant carries its own fields, and the variant tag says which is active, so a value is never read as the wrong type. Writing `union` is refused.

This is set out under [sizes, bit-casts and no unions](../design.md#sizes-bit-casts-and-no-unions).

## Example

`union` is not a keyword, so a declaration using it is refused.

```fahr-refused
union Value {
    panic i64 whole;
    f64 real;
}
```

Use an [`enum`](enum.md) with payloads instead: `enum Value { whole(panic i64), real(f64) }` holds one of the two at a time and remembers which.

## In HOL4

`union` is not in Fahr's grammar, so the definition has no rule for it. The sum type the definition does carry is [`enum`](enum.md).

## See also

[`enum`](enum.md), [`struct`](struct.md), [sizes, bit-casts and no unions](../design.md#sizes-bit-casts-and-no-unions)

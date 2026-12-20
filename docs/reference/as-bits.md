<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>as bits</code> bit cast</h1>

*Types.*

## Synopsis

```
value as bits type
value as bits mode inttype
```

## Description

`as bits` reinterprets a value's bits as another type of the same [`bitSize`](../design.md#sizes-bit-casts-and-no-unions), keeping every bit unchanged. It is a cast between plain-bits types: a type is plain-bits when every bit pattern is a value of it. The integer types are, and so are the floats, since an [`f32`](f32.md) or an [`f64`](f64.md) names a value for every pattern, NaNs included.

On a float this reads its IEEE 754 encoding as the same-size integer: an `f32` casts to a 32-bit integer, `u32` or `i32`, and an `f64` to a 64-bit one, `u64` or `i64`. The reverse direction, an integer's bits read as the float of the same size, is written the same way. Both sides must match in `bitSize`, so an `f32` cast to a 64-bit integer is refused, and a type that leaves some pattern out, such as a range type, cannot be a bit cast's source.

## Example

```fahr
ngc panic i64 main() {
    f64 a = 1.0;
    modulo u64 b = a as bits u64;
    ret if (b == 4607182418800017408) 1 else 0;
}
```

Result:

```text
exit 1
```

The bits read back give the value unchanged.

```fahr
ngc panic i64 main() {
    f32 a = 1.5;
    modulo u32 b = a as bits modulo u32;
    f32 c = b as bits f32;
    ret if (c == a) 1 else 0;
}
```

Result:

```text
exit 1
```

A bit cast keeps every bit, so the two types must have the same `bitSize`; an `f32` to a 64-bit integer is refused.

```fahr-refused
ngc panic i64 main() {
    f32 a = 1.5;
    modulo u64 b = a as bits modulo u64;
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet cover floats, so the float cases of `as bits` have no HOL4 fact yet. See the `fahr` theory in [hol/](../../hol).

## See also

[`f32`](f32.md), [`f64`](f64.md), [`as`, and casts](as.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>bitSize</code>, <code>byteSize</code>, <code>byteBits</code></h1>

*Types.*

## Synopsis

```
bitSize(value)
byteSize(value)
byteBits()
```

## Description

These queries give how much memory a value takes.

- **`bitSize(x)`** is the number of bits the value `x` takes in memory, padding and an `enum`'s tag included. Array elements pack by width, so `bitSize` of a `panic i4[10]` is 40.
- **`byteSize(x)`** is `bitSize(x)` divided by `byteBits()`, rounded up, so the `byteSize` of a `panic u8` is 1.
- **`byteBits()`** is 8, the number of bits in a byte. It never changes, and the compiler folds it to a constant; it is there so code can say why it divides.

Each gives a plain number, so it can be stored in an integer or used in arithmetic. How the compiler lays out a struct is its own choice and may change between versions, so a program should not store the `bitSize` of a struct.

The design gives these queries over a type as well, as `bitSize(i64)`. frc does not accept that yet: it takes a *value*, not a type name. See the note below.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 x = 5;
    panic i64 bits = bitSize(x);
    panic i64 bytes = byteSize(x);
    panic i64 inByte = byteBits();
    print(`${bits} bits, ${bytes} bytes, ${inByte} bits per byte\n`);
    ret bits;
}
```

Result:

```text
exit 64
stdout:
64 bits, 8 bytes, 8 bits per byte
```

Array elements pack by width, so ten `i4` take 40 bits, not 80.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i4[10] a = 0;
    panic i64 bits = bitSize(a);
    print(`${bits}\n`);
    ret bits;
}
```

Result:

```text
exit 40
stdout:
40
```

A type name is not accepted in place of a value yet, so `bitSize(i64)` is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 b = bitSize(i64);
    ret b;
}
```

## In HOL4

The `fahr` theory does not define `bitSize`, `byteSize` or `byteBits`; the sizes a value takes in memory are not part of the core's definition, which is about meaning rather than layout: see [hol/](../../hol).

## See also

[`as bits`](as-bits.md), [`i4`](i4.md), [`u8`](u8.md), [Arrays](array.md)

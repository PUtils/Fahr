<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Arrays</h1>

*Types.*

## Synopsis

```
panic i64[3] name = 0;
```

## Description

A fixed array holds a set number of elements of one type, written `T[n]`, where `n` is the length. Like any value, an array is cleared with `= 0`, which clears every element; its elements are then written by index, `a[0] = ...`. An index is proved inside the array: a constant past the end is a compile error, and a variable index must be proved in range (see [range types](range-type.md)).

`a.len` is the length. A `for (T x in a)` loop visits the elements in order; with `edit` it writes them in place. Elements pack by width, so a `panic i4[10]` takes 10 nibbles.

A literal such as `[10, 20, 12]` gives an array all its elements at once, one for each; an array is also cleared with `= 0` and its elements assigned by index.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64[3] a = 0;
    a[0] = 10;
    a[1] = 20;
    a[2] = 12;
    panic i64 sum = 0;
    for (panic i64 x in a) {
        sum = sum + x;
    }
    print(`length ${a.len}, sum ${sum}\n`);
    if (sum is Undefined) { ret 0; }
    ret sum;
}
```

Result:

```text
exit 42
stdout:
length 3, sum 42
```

An array literal gives every element at once.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [10, 20, 12];
    panic i64 x = a[1];
    if (x is Undefined) { ret 0; }
    ret x;
}
```

Result:

```text
exit 20
```

A literal whose length does not match the array is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64[3] a = [10, 20];
    ret 0;
}
```

An index past the end is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64[3] a = 0;
    a[3] = 1;
    ret 0;
}
```

## In HOL4

In the `fahr` theory, `Array (num option) kind` is a constructor of the `kind` type, and an array value is `Arr (value list)`. `has (Array n k) v` holds when `v` is `Arr vs` whose length is `n` and whose every element `has k`: see the `fahr` theory in [hol/](../../hol).

## See also

[`[]` index](index.md), [`.` field and `.len`](field.md), [`for (T x in xs)`](for-each.md), [range types](range-type.md), [`struct`](struct.md)

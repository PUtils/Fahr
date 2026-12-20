<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>[]</code> index</h1>

*Operators.*

## Synopsis

```
array[i]
```

## Description

Reads the element of an array at a position, counting from 0, or [assigns](assign.md) to it. Every index is proved to be inside the array. A constant past the end, `a[5]` on a length-3 array, is a compile error; an index that is a variable must be proved to be in range, as with `if (i in 0..n)`, or it is refused. So an index out of range never happens at run time: it is caught when the program is built.

An array's length is its [`.len`](field.md). Indexing a [`str`](str.md) by byte is not this operator; a `str` is read by code point with [`at`, `slice`](slice.md) and [`count()`](count.md).

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64[3] a = 0;
    for (panic i64 i = 0; i < 3; i++) { a[i] = (i + 1) * 10; }
    print(`${a[0]} ${a[2]}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
10 30
```

A constant index past the end is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64[3] a = 0;
    ret a[5];
}
```

An index that is a variable and is not proved to be inside the array is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64[3] a = 0;
    panic i64 i = 5;
    ret a[i];
}
```

## In HOL4

The expression is `Index a c i`, worked out as `index v i` once `a` and `i` are evaluated; `index (Arr vs) (Num i)` is the `i`th element when `0 <= i` and `i < LENGTH vs`, and `Refuse` otherwise, the run-time face of the rule that the compiler proves in range beforehand: see the `fahr` theory in [hol/](../../hol).

## See also

[`.` field and `.len`](field.md), [`=` assignment](assign.md), [`slice`, `at`](slice.md), [`for` each](for-each.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>struct</code></h1>

*Types.*

## Synopsis

```
struct Name {
    panic i64 field;
    ...
}
```

## Description

A struct groups named fields into one type. Each field is written as a type and a name, as a variable is. A struct value is cleared with `= 0`, which clears every field; the fields are then written and read with `.`, as `p.x`. The compiler may reorder fields to save space, so a program should not depend on their layout; [`ordered struct`](../design.md#sizes-bit-casts-and-no-unions) keeps the written order, laid out as C does, and `lazy struct` allows [`over`](../design.md#changing-a-mode-over) on all of it.

A [struct literal](struct-literal.md) makes a struct from its fields, `Point { x: 1, y: 2 }`. A struct can also start as `= 0`, and its fields are then assigned one by one.

## Example

```fahr
host void print(read str text) = 1;
struct Point {
    panic i64 x;
    panic i64 y;
}
ngc panic i64 main() {
    Point p = 0;
    p.x = 30;
    p.y = 12;
    panic i64 sum = p.x + p.y;
    print(`(${p.x}, ${p.y})\n`);
    if (sum is Undefined) { ret 0; }
    ret sum;
}
```

Result:

```text
exit 42
stdout:
(30, 12)
```

## In HOL4

In the `fahr` theory, `Struct ((string # kind) list)` is a constructor of the `kind` type, and a struct value is `Rec ((string # value) list)`. `has (Struct fs) v` holds when `v` is `Rec vs` whose fields match `fs` in name, kind and order: see the `fahr` theory in [hol/](../../hol).

## See also

[Struct literals](struct-literal.md), [`.` field and `.len`](field.md), [Arrays](array.md), [`enum`](enum.md)

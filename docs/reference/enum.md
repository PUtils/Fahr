<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>enum</code> sum type</h1>

*Types.*

## Synopsis

```
enum Name { case, case, ... }
enum Name { case(type name, ...), ... }
enum Name : INTTYPE { case = number, ... }
```

## Description

A value that is one of several kinds. One keyword covers a plain enum, whose cases are bare names, and an enum with payloads, whose cases carry fields written type first, as a declaration is.

A value is laid out like a [struct](../design.md#sum-types-match-and-switch): the tag first, sized to the number of cases, then the payload, sized for the largest case. The compiler picks the smallest tag that fits, a `u8` for up to 256 cases, or the type stated after `:`, as `enum Http : u16`.

Each case is a struct of its payload; a payload field with no name of its own is `value`. A case's name is written with its enum's, `Shape.circle`, but short where the type is known, such as a declaration, a return, an argument, a [`match`](match.md) arm or a [`switch`](switch.md) case. An enum with cases is taken apart by [`match`](match.md).

## Example

A payload is read through its field name inside a `match` arm.

```fahr
enum Shape { circle(modulo i64 r), rect(modulo i64 w, modulo i64 h), empty }
ngc modulo i64 main() {
    Shape s = rect(3, 4);
    modulo i64 a = match (s) {
        circle c => c.r * c.r,
        rect q => q.w * q.h,
        empty => 0,
    };
    ret a;
}
```

Result:

```text
exit 12
```

A plain enum has bare cases, and a stated tag type carries a number per case.

```fahr
enum Color { red, green, blue }
enum Http : u16 { ok = 200, not_found = 404 }
ngc panic i64 main() {
    Color c = green;
    Http h = Http.not_found;
    panic i64 a = match (c) {
        red => 0,
        green => 1,
        blue => 2,
    };
    panic i64 b = match (h) {
        ok => 10,
        not_found => 20,
    };
    ret a + b;
}
```

Result:

```text
exit 21
```

A payload field with no name of its own is `value`.

```fahr
host void print(read str text) = 1;
enum Box { hold(modulo i64), empty }
ngc panic i64 main() {
    Box b = hold(7);
    match (b) {
        hold x => { print("holds " + x.value.toStr() + "\n"); }
        empty => { print("empty\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
holds 7
```

A generic enum is not yet accepted.

```fahr-refused
enum Maybe<T> { one(T), none }
ngc panic i64 main() { ret 0; }
```

A stated-tag case gives its number back with `as`.

```fahr
enum Http : u16 { ok = 200, not_found = 404 }
ngc panic i64 main() {
    Http h = ok;
    panic i64 n = h as panic i64;
    ret n;
}
```

Result:

```text
exit 200
```

## In HOL4

The `fahr` theory does not yet define `enum`: its value and kind do not yet carry a sum type, and `frc` does not yet express an enum in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`match`](match.md), [`switch`](switch.md)

<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>.</code> field access and <code>.len</code></h1>

*Operators.*

## Synopsis

```
value.field
value.len
```

## Description

Reaches a field of a struct by name, `p.x`, to read it or to [assign](assign.md) to it. A field that does not exist on the type is a compile error. `.` is also how a method or a built-in such as [`toStr()`](to-str.md) is called on a value.

`.len` is the length of an array or a [`str`](str.md): for an array, the number of elements; for a `str`, the number of bytes, which is [`count()`](count.md) for code points. It is a plain number, not a field, and reads like one.

## Example

```fahr
host void print(read str text) = 1;
ordered struct Point { panic i64 x; panic i64 y; }
ngc panic i64 main() {
    Point p = 0;
    p.x = 3;
    p.y = 4;
    panic i64[5] a = 0;
    str s = "héllo";
    print(`${p.x} ${p.y} ${a.len} ${s.len}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
3 4 5 6
```

The `é` is two bytes in UTF-8, so the five-character string has a `.len` of 6.

## In HOL4

A field read is `Field a f`, worked out as `bind (eval a) (field f)`, which looks `f` up in the struct; `.len` is `Length a`, which gives the number of elements of an array or the number of bytes of a `str`: see the `fahr` theory in [hol/](../../hol).

## See also

[`[]` index](index.md), [`=` assignment](assign.md), [`count()` on a `str`](count.md), [`str`](str.md)

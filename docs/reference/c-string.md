<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> C strings</h1>

*Types.*

## Synopsis

```
panic i8[6] c = c"hello";
```

## Description

A C string is an array of `i8` ending in 0, as C keeps text. It is written `c"hello"`, and fills an `i8` array with the text's UTF-8 bytes and a 0 after them, so `c"hello"` takes six elements. Each byte is kept as it is, so a byte past 127 reads as a negative `i8`: `c"é"` gives `-61 -87 0`. The [escapes](escapes.md) work as in any text, and `\0` puts a 0 inside it.

The array has room for every byte and the 0 at the end, or the program is refused, so a C string always ends in 0. A longer array is filled with 0 after it.

A C string goes only to an `i8` array: to a variable, or lent to a `read` parameter of type `i8[]`. A [string literal](string-bytes.md) without the `c` fills a `u8` array with no 0 at the end.

## Example

```fahr
host void print(read str text) = 1;

ngc panic i64 length(read panic i8[] s) {
    panic i64 n = 0;
    for (panic i64 i = 0; i < s.len; i++) {
        panic i8 b = s[i];
        if (b is Undefined or b == 0) { ret n; }
        n = n + 1;
    }
    ret n;
}

ngc panic i64 main() {
    panic i8[6] c = c"hello";
    panic i8[8] d = c"h\u{e9}!";
    print(`${c[0]} ${c[5]} ${length(c)}\n`);
    print(`${d[1]} ${d[2]} ${d[7]} ${length(d)}\n`);
    panic i64 n = length(c);
    if (n is Undefined) { ret 0; }
    ret n;
}
```

Result:

```text
exit 5
stdout:
104 0 5
-61 -87 0 4
```

An array with no room for the 0 at the end is refused.

```fahr-refused
ngc panic i64 main() {
    panic i8[5] c = c"hello";
    ret 0;
}
```

A C string is `i8`, so it does not fill a `u8` array.

```fahr-refused
ngc panic i64 main() {
    panic u8[6] c = c"hello";
    ret 0;
}
```

## In HOL4

A C string is the constant `Text`, its bytes with a 0 for the end and for each element of a longer array after it, as in `(Text "hi\000")`. The `fahr` theory reads it as it reads any text in an array's place: `eval h s d (Text t)` is `Arr (MAP (\c. Num (&ORD c)) t)`, and `has (Array n k)` takes it only when its length is the array's. See the `fahr` theory in [hol/](../../hol).

## See also

[A string as bytes](string-bytes.md), [Literals](literals.md), [Escapes](escapes.md), [`str`](str.md), [Arrays](array.md)

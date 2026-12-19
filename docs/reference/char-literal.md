<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Character literals</h1>

*Concepts.*

## Synopsis

```
'a'
```

## Description

A character literal is a single character in single quotes, and it is a number: the character's Unicode code point. It is not a [`str`](str.md).

An ASCII character, code point 0 to 127, can be given to any integer type, so `'a'` is `97` and follows that type's [overflow mode](../design.md#overflow-modes) like any other number. A non-ASCII character, a code point above 127, into a `u8` or `i8` is a compile error: it is written into a wider type, as in `panic u32 e = 'é';`. A code point too large even for its destination, such as `'😀'` (code point 128512) into a `u8`, is refused under `panic`.

Current frc still accepts a non-ASCII code point that fits the destination's width, for example `'é'` (233) into a `u8`; that is a known deviation from this rule and is being corrected, after which such a literal is a compile error and this page shows it as a refused example.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic u8 a = 'a';
    panic u32 e = 'é';
    print(a.toStr() + " " + e.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
97 233
```

A code point that does not fit the destination under `panic` is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 c = '😀';
    ret 0;
}
```

## In HOL4

A character literal is a number, its code point, and `code_point c` in the `fahrStr` theory says which numbers are code points; it has no separate constructor: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [escapes](escapes.md), [`u8`](u8.md), [`u32`](u32.md), [`as`, and casts](as.md)

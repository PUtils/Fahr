<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> A string as bytes</h1>

*Types.*

## Synopsis

```
panic u8[5] b = "hello";
```

## Description

A string literal, written where an array of bytes is expected, fills the array with the string's UTF-8 bytes, one byte to an element. A [`str`](str.md) is UTF-8 inside, and this is those same bytes laid into the array, so `"hello"` gives the five bytes `104 101 108 108 111`.

This is a plain string literal in an array's place, not a [`str`](str.md) value and not a [C string](c-string.md): a C string is an array of `i8` ending in `0`, written `c"hello"`. The array's memory is given with [`gc` or `ngc`](gc-ngc.md) as for any array.

## Example

The bytes of a string literal are laid into a `u8` array, which [`print`](print.md) then writes as raw bytes.

```fahr
host void print(read panic u8[] text) = 1;

ngc void main() {
    panic u8[5] b = "hello";
    print(b);
}
```

Result:

```text
exit 0
stdout:
hello
```

## In HOL4

The bytes are a constant: the array holds the literal's UTF-8 bytes, and the `fahr` theory reads them as it reads any array of that type.

## See also

[`str`](str.md), [`print`](print.md), [`gc`, `ngc`](gc-ngc.md)

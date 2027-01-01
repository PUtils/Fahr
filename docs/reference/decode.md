<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>decode()</code>, <code>encode()</code></h1>

*Built in.*

## Synopsis

```
str s = decode(raw, encoding){fallback};
option<list<modulo u8>> bytes = encode(s, encoding);
```

## Description

A [`str`](str.md) is always UTF-8 inside. `decode` and `encode` convert at the edges, from bytes in another encoding and back.

`decode(raw, encoding){fallback}` gives a `str` of the bytes in `raw`, an array of `modulo u8`, read in `encoding`. Each sequence of bytes that is not a character in the encoding becomes `fallback`, a `str`, where the WHATWG Encoding Standard's decoders put U+FFFD; the rest is decoded as the standard decodes it. The fallback is always written, and `{""}` drops what is not in the encoding. A byte-order mark is not looked for: the bytes are read in the encoding named, and a mark at the start is a character like any other.

`encode(s, encoding)` gives an [`option`](option.md) of a [`list<modulo u8>`](list.md): `some` with the bytes of `s` in `encoding`, or `none` when `s` has a character the encoding has not. No character is replaced, since any replacement, such as `?`, could be in the text itself. The list is new, and it goes into a variable, as a list that a function gives back does.

The encodings are named as identifiers: `utf8`, `utf16le` and `utf16be`; the single-byte encodings of the WHATWG Encoding Standard, `ibm866`, `iso88592` to `iso88598`, `iso88598I`, `iso885910`, `iso885913` to `iso885916`, `koi8R`, `koi8U`, `macintosh`, `windows874`, `windows1250` to `windows1258`, `xMacCyrillic` and `xUserDefined`; and `ascii`, whose bytes are 7 bits, and `latin1`, ISO-8859-1, whose byte n is U+00n. These two are not the standard's, which takes both names for `windows1252`.

The room for what `decode` gives is known from the array's length: each byte is at most a character of three bytes, or the fallback.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    modulo u8[6] raw = [99, 97, 102, 233, 255, 33];
    print(decode(raw, windows1252){"?"} + "\n");
    print(decode(raw, utf8){"?"} + "\n");
    option<list<modulo u8>> bytes = encode("café", utf16le);
    match (bytes) {
        some b => { print(`${b.value.len} bytes\n`); }
        none => { print("not in it\n"); }
    }
    option<list<modulo u8>> euro = encode("5 €", latin1);
    match (euro) {
        some b => { print(`${b.value.len} bytes\n`); }
        none => { print("not in latin1\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
caféÿ!
caf??!
8 bytes
not in latin1
```

## Refused

`decode` always has its fallback.

```fahr-refused
ngc panic i64 main() {
    modulo u8[2] raw = [104, 105];
    str s = decode(raw, utf8);
    ret s.len;
}
```

It takes an array of `modulo u8`.

```fahr-refused
ngc panic i64 main() {
    panic i64[2] raw = [104, 105];
    str s = decode(raw, utf8){"?"};
    ret s.len;
}
```

What `encode` gives is put in a variable, as with any list made for the program.

```fahr-refused
ngc panic i64 main() {
    match (encode("hi", utf8)) {
        some b => { ret 1; }
        none => { ret 0; }
    }
}
```

Not compiled yet: `decode` of a `list<modulo u8>`, or of an array whose length the function does not know, such as a `read modulo u8[]` parameter, since the room for the result is not known there; a fallback on `encode`; and the multi-byte encodings `gbk`, `gb18030`, `big5`, `eucJp`, `iso2022Jp`, `shiftJis` and `eucKr`.

```fahr-refused
ngc panic i64 main() {
    list<modulo u8> raw = [104, 105];
    str s = decode(raw, utf8){"?"};
    ret s.len;
}
```

## In HOL4

frc's HOL4 form does not take `decode` or `encode` yet: `frc prove` and `frc hol` refuse a program that has either. See the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`list`](list.md), [`option`](option.md), [`c"..."` C strings](c-string.md), [`split`, `join`](split.md)

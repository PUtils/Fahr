# API reference - encoding.ifahr

Bytes written as text: hexadecimal, base32 and base64 (RFC 4648), and the percent-encoding of URLs (RFC 3986).
Bytes are a `list<modulo u8>`. What a function writes has room for 65536 bytes of text, and one that would be
longer throws `TextError.tooLong`.

Capabilities: none.

## Enums

### TextError
Why a writer could not give back its text: it would be longer than its room of 65536 bytes.

```fahr
enum TextError {
    tooLong;
}
```

## Functions

### toHex
The bytes as hexadecimal, two lowercase digits a byte.

```fahr
ngc throws(TextError) str toHex(read list<modulo u8> data)
```

### toBase64
The bytes in base64, with `=` padding to a whole group of four.

```fahr
ngc throws(TextError) str toBase64(read list<modulo u8> data)
```

### toBase64Url
The bytes in the URL-safe base64, `-` and `_` for `+` and `/`, without padding.

```fahr
ngc throws(TextError) str toBase64Url(read list<modulo u8> data)
```

### toBase32
The bytes in base32, with `=` padding to a whole group of eight.

```fahr
ngc throws(TextError) str toBase32(read list<modulo u8> data)
```

### percentEncode
`s` for a URL: its UTF-8 bytes, each as `%` and two uppercase hexadecimal digits, but for the letters, the digits
and `-._~`, which stay as they are.

```fahr
ngc throws(TextError) str percentEncode(read str s)
```


# API reference - num.ifahr

Reading whole numbers from text, and writing them in any base from 2 to 36. Digits past 9 are the letters
`a` to `z`, read in either case and written in lower case. A number in base ten is written with the
language's own `toStr()`.

Capabilities: none.

## Enums

### NumError
Why text is not a number: it has no digits, it has a character that is not a digit of the base, or the
number does not fit the type it is read as.

```fahr
enum NumError {
    empty, badDigit, tooLarge;
}
```

## Functions

### fromStr
Reads `s` as a number in base ten, with a `-` or `+` in front if it has one. A `panic i64` holds
-(2^63 - 1) to 2^63 - 1, so -2^63 is `tooLarge`.

```fahr
ngc result<panic i64, NumError> fromStr(read str s)
```

### fromBase
Reads `s` as a number in `base`, with a `-` or `+` in front if it has one.

```fahr
ngc result<panic i64, NumError> fromBase(read str s, i64 in 2..37 base)
```

### unsignedFromBase
Reads `s` as a number in `base` that is 0 or more, up to the largest `u64`, with no sign.

```fahr
ngc result<modulo u64, NumError> unsignedFromBase(read str s, i64 in 2..37 base)
```

### toBase
Writes `x` in `base`, with a `-` in front when it is negative, and `Undefined` when it is.

```fahr
ngc str toBase(panic i64 x, i64 in 2..37 base)
```

### unsignedToBase
Writes `x` in `base`, taking all its 64 bits as a number 0 or more.

```fahr
ngc str unsignedToBase(modulo u64 x, i64 in 2..37 base)
```

### toHex
Writes `x` in base 16, with no prefix.

```fahr
ngc str toHex(modulo u64 x)
```


<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Literals</h1>

*Concepts.*

## Synopsis

```
42        0xFF      0b1010     1_000_000      // integers
1.5                                           // a float
true      false                               // bool
"hello"   c"hello"  'a'                        // a str, a C string, a character
```

## Description

A literal writes a value directly in the source. A number is written the same way whatever its type: where it goes decides the type, and the same `42` serves an `i8` or a `u256`. A literal that does not fit its destination is a compile error, in every [overflow mode](overflow-modes.md).

**Integers.** An integer is written in one of three bases, and `_` may separate its digits for readability:

| Form | Base | Example |
|---|---|---|
| plain | decimal | `1_000_000` |
| `0x…` | hexadecimal | `0xFF`, `0xFF_FF` |
| `0b…` | binary | `0b1010` |

The base prefix is lower-case: `0X` and `0B` are not accepted. There is no octal form, no `e`/`E` exponent, and no type suffix such as `42i64`; each of those reads as a number running into a name and is refused.

**Floats.** A float literal has a digit, a dot and a digit, as in `1.5`, and is read exactly and rounded once to its type. A leading or trailing dot (`.5`, `5.`) and an exponent (`1.5e3`) are not accepted.

**`bool`.** The two values are `true` and `false`.

**Text.** A [`str`](str.md) is written in double quotes, `"hello"`, and holds UTF-8; see [escapes](escapes.md) for `\n` and the rest, and [templates](templates.md) for `` `${x}` ``. A [C string](c-string.md), an `i8` array ending in 0, is written `c"hello"`. A [character literal](char-literal.md) `'a'` is a single character as a number, its code point.

## Example

The three integer bases, with `_` separators, all read as plain numbers.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 dec = 1_000_000;
    panic i64 hex = 0xFF;
    panic i64 bin = 0b1010;
    print(`${dec} ${hex} ${bin}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
1000000 255 10
```

A `bool`, a `str` and a character literal. The character `'A'` is its code point, 65.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    bool flag = true;
    str greeting = "hi";
    panic u8 letter = 'A';
    print(`${flag} ${greeting} ${letter}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
true hi 65
```

A float literal is read exactly; here `1.5` is below `2.0`, so the program returns 3.

```fahr
ngc panic i64 main() {
    f64 half = 1.5;
    ret if (half < 2.0) 3 else 9;
}
```

Result:

```text
exit 3
```

A form that is not a number — an exponent, an octal prefix or a type suffix — reads as a number running into a name and is refused.

```fahr-refused
ngc panic i64 main() {
    f64 x = 1.5e3;
    ret 0;
}
```

The compiler reports `a number cannot run into a name, or end in _`.

A literal that does not fit its destination is refused, whatever the mode.

```fahr-refused
ngc panic i64 main() {
    modulo u8 y = 300;
    ret 0;
}
```

The compiler reports `this number does not fit in modulo u8`.

## Notes

Because `_` may separate digits but may not end a number, `1_000` is a million-friendly thousand while `1000_` is refused. A character literal is a number, not a `str`, so `'a'` is 97 and follows its destination's overflow mode; a non-ASCII character goes into a wider type, as `panic u32 e = 'é';`. See [character literals](char-literal.md).

## In HOL4

A number literal is `Const i`, an `int`, in the `fahr` theory, and it evaluates to the value `Num i`. The surface form — the base prefix, the `_` separators — is resolved by the reader before the theory sees the program, exactly as an [escape](escapes.md) is, so there is no per-base fact in the theory: a hexadecimal `0xFF` and a decimal `255` are the one term `Const 255`. The forms themselves are the reader's rule, not covered by the theory. See the `fahr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [character literals](char-literal.md), [escapes](escapes.md), [templates](templates.md), [overflow modes](overflow-modes.md), [`as`, and casts](as.md)

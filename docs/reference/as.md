<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>as</code> cast</h1>

*Operators.*

## Synopsis

```
value as type
value as mode type
```

## Description

Changes a value from one number type to another. A value that does not fit the target follows an [overflow mode](../design.md#overflow-modes): the one written in the cast, as in `big as clamp u8`, or, with none written, the mode of where the result goes. Where there is nowhere to take a mode from, as inside a comparison, the mode must be written. A cast whose target is `panic` on an unsigned type, or a plain range, is refused unless the value is proved to fit.

Widening always fits, so `a as panic i64` from a narrower type never needs a mode.

## Example

```fahr
ngc panic i64 main() {
    panic i32 a = 7;
    panic i64 b = a as panic i64;
    ret 0;
}
```

Result:

```text
exit 0
```

A value too large for the target clamps when the cast says `clamp`.

```fahr
ngc panic i64 main() {
    panic i64 big = 300;
    clamp u8 a = big as clamp u8;
    ret 0;
}
```

Result:

```text
exit 0
```

Narrowing into a `panic` unsigned type that cannot be proved to fit is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 big = 300;
    panic u8 a = big as panic u8;
    ret 0;
}
```

## In HOL4

The expression is `Cast c b e`, worked out as `bind (bind (eval b e) (put b)) (put c)`: the value is made under its old destination `b`, then put into the new destination `c`, whose mode decides what happens to a value that does not fit: see the `fahr` theory in [hol/](../../hol).

## See also

[overflow modes](modulo.md), [`+` addition](add.md)

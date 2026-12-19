<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>modulo</code></h1>

*Overflow modes.*

## Synopsis

```
modulo i64 name = value;
```

## Description

One of the five [overflow modes](../design.md#overflow-modes), written in front of an integer type. Every integer type carries a mode, and a type with none is a compile error. Under `modulo`, a value past the type's range wraps around it, as C's unsigned arithmetic does: on a `modulo u8`, 250 + 10 is 4. The destination decides, so an expression written into a `modulo` variable or field wraps, whatever its operands' modes are. On a range type, the value wraps around the range rather than the whole type.

## Example

```fahr
ngc panic i64 main() {
    modulo u8 a = 250;
    modulo u8 b = a + 10;
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The mode is `Modulo`, and `fit` gives `SOME Modulo => Fits (wrap_into (from d) (to d) i)`: a value outside the destination is wrapped into it: see the `fahr` theory's `fahrInt` ancestor in [hol/](../../hol).

## See also

[`clamp`](clamp.md), [`panic`](panic.md), [`wassertive`](wassertive.md), [`as` cast](as.md)

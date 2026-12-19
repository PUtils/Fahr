<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>clamp</code></h1>

*Overflow modes.*

## Synopsis

```
clamp i64 name = value;
```

## Description

One of the five [overflow modes](../design.md#overflow-modes), written in front of an integer type. Under `clamp`, a value past the type's range stays at the nearest end: on a `clamp u8`, 200 + 100 is 255, and a difference below zero is 0. The destination decides, so an expression written into a `clamp` variable or field clamps. On a range type, the value stays at the range's ends rather than the type's.

## Example

```fahr
ngc panic i64 main() {
    clamp u8 a = 200;
    clamp u8 b = a + 100;
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The mode is `Clamp`, and `fit` gives `SOME Clamp => Fits (if i < from d then from d else to d - 1)`: a value below the destination becomes its first number, and one above becomes its last: see the `fahr` theory's `fahrInt` ancestor in [hol/](../../hol).

## See also

[`modulo`](modulo.md), [`panic`](panic.md), [`assertive`](assertive.md), [`as` cast](as.md)

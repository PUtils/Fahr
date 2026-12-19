<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>panic</code></h1>

*Overflow modes.*

## Synopsis

```
panic i64 name = value;
```

## Description

One of the five [overflow modes](../design.md#overflow-modes), written in front of an integer type. `panic` does two things, by the sign of the type:

- On a **signed** type, overflow gives [`Undefined`](https://github.com/PUtils/microFahr/blob/main/docs/reference/undefined.md). The type's lowest value is reserved to stand for it, so a `panic i64` must be tested with `is Undefined` before it is used where a value is needed.
- On an **unsigned** type, there is no room for `Undefined`, so arithmetic is instead proved not to go outside the range at compile time, as microFahr's plain unsigned types are. A sum, difference or product that cannot be proved to fit is a compile error.

This is the mode that keeps a wrong result from passing silently: it either marks it `Undefined` or refuses the program.

## Example

```fahr
ngc panic i64 main() {
    panic u8 a = 1;
    panic u8 b = a + 1;
    ret 0;
}
```

Result:

```text
exit 0
```

On an unsigned type, arithmetic that cannot be proved in range is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 s = 200 + 100;
    ret 0;
}
```

## In HOL4

The mode is `Panic`, and `fit` gives `SOME Panic => if holds_undefined d then Undef else Refused`: where the destination can hold `Undefined` (a signed type with no range) a value that does not fit becomes `Undefined`, and otherwise the program is refused, so the compiler must prove it fits: see the `fahr` theory's `fahrInt` ancestor in [hol/](../../hol).

## See also

[`modulo`](modulo.md), [`clamp`](clamp.md), [`assertive`](assertive.md), [`wassertive`](wassertive.md)

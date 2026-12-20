<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>Undefined</code></h1>

*Keywords and statements.*

## Synopsis

```
Undefined
```

## Description

`Undefined` is the one reserved value of every signed integer type and pointer: the value of something that has no answer. It is the lowest number of each type, so a type gives up one value to hold it.

A [`panic`](panic.md) operation on a signed type gives `Undefined` where the result would not fit, and signed arithmetic spreads it: anything computed from `Undefined` is `Undefined`. Because it is the value of what went wrong, it is never used as if it were a number: a value that is compared, used as an index or a divisor, or passed to a host call must first be proved not to be `Undefined`, by [`is Undefined`](is-undefined.md), [`else`](default.md) or [`skip`](skip.md), or it is a compile error. A [range type](../design.md#number-widths) is never `Undefined`, so a value of one needs no such proof.

## Example

An overflow in `panic` gives `Undefined`, which [`is Undefined`](is-undefined.md) then catches.

```fahr
ngc panic i64 main() {
    panic i8 a = 100;
    panic i8 b = a + a;
    if (b is Undefined) {
        ret 42;
    }
    ret 0;
}
```

Result:

```text
exit 42
```

## In HOL4

`Undefined` is a constructor of the `value` type in the `fahr` theory, beside `Num`, `Bool`, `Arr` and `Rec`. A destination holds it only where its type has room for it, `holds_undefined`, and signed arithmetic on `Undefined` gives `Undefined` again. See the `fahr` theory in [hol/](../../hol).

## See also

[`is Undefined`](is-undefined.md), [`skip`](skip.md), [`panic`](panic.md)

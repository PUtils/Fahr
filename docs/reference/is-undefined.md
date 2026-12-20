<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>is Undefined</code></h1>

*Keywords and statements.*

## Synopsis

```
value is Undefined
```

## Description

`value is Undefined` is a `bool`: it holds when `value` is the [`Undefined`](undefined.md) of its type. It is the test that proves a value: once `if (x is Undefined)` has been taken one way, the compiler knows on the other way that `x` is a number, so `x` can then be compared, indexed with, divided by or sent to a host call.

It is one of the three ways to handle a possibly-`Undefined` value, beside [`else`](default.md) on a declaration and [`skip`](skip.md); a value that is used without one of them where it must be defined is a compile error.

## Example

```fahr
ngc panic i64 main() {
    panic i64 a = 5;
    panic i64 r = a * a;
    if (r is Undefined) {
        ret 1;
    }
    ret r;
}
```

Result:

```text
exit 25
```

## In HOL4

The test is `IsUndefined d e` in the `fahr` theory: `eval` works `e` out in destination `d` and gives `Bool` true exactly when the value is `Undefined`. See the `fahr` theory in [hol/](../../hol).

## See also

[`Undefined`](undefined.md), [`skip`](skip.md), [`panic`](panic.md)

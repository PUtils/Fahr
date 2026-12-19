<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>wassertive</code></h1>

*Overflow modes.*

## Synopsis

```
wassertive i64 name = value;
```

## Description

One of the five [overflow modes](../design.md#overflow-modes), written in front of an integer type. Under `wassertive`, a value that does not fit wraps, exactly as [`modulo`](modulo.md) does, but the overflow is counted as a warning. Like `assertive`, it says nothing: no text goes anywhere. It is the mode for code that should wrap like `modulo` while still recording that a value went out of range.

## Example

```fahr
ngc panic i64 main() {
    wassertive u8 a = 250;
    a = a + 10;
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The mode is `Wassertive`, and `fit` gives `SOME Wassertive => Warns (wrap_into (from d) (to d) i)`: the value is wrapped into the destination as under `modulo`, and the `Warns` result carries the wrapped number together with the count the run keeps: see the `fahr` theory's `fahrInt` ancestor in [hol/](../../hol).

## See also

[`assertive`](assertive.md), [`modulo`](modulo.md), [`panic`](panic.md)
